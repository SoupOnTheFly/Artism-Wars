"""Turns the rows of tools/loadout_lab.gd into tables.

  python3 tools/loadout_report.py fights ROWS...    [--top=FILE] [--names=N]
  python3 tools/loadout_report.py matches ROWS...
  python3 tools/loadout_report.py named ROWS...     fights or matches of --loadouts
  python3 tools/loadout_report.py heroes ROWS...
  python3 tools/loadout_report.py hero_matches ROWS...

fights fits what each family, and each pair of families, adds to an army, so
that every combination gets a rating from all fights of its families instead
of from its own two. --top writes the N highest and lowest rated ones to a
file for loadout_lab.gd's --loadouts. Needs numpy.
"""
import itertools
import json
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np


def rows_of(paths):
    out = []
    for p in paths:
        with open(p) as f:
            for line in f:
                try:
                    out.append(json.loads(line))
                except ValueError:
                    pass  # the last row of a run that is still going
    return out


def families_of(rows):
    return sorted({f for r in rows for f in r["a"] + r["b"]})


def design(rows, fams, pairs):
    """One line per row: +1 for what the first side has, -1 for the second."""
    at = {f: i for i, f in enumerate(fams)}
    pair_at = {p: len(fams) + i for i, p in enumerate(itertools.combinations(fams, 2))} if pairs else {}
    x = np.zeros((len(rows), len(fams) + len(pair_at) + 1), dtype=np.float32)
    for i, r in enumerate(rows):
        for side, sign in (("a", 1), ("b", -1)):
            for f in r[side]:
                x[i, at[f]] += sign
            if pairs:
                for p in itertools.combinations(sorted(r[side]), 2):
                    x[i, pair_at[p]] += sign
        x[i, -1] = -1 if r["swap"] else 1  # what the left side of the map is worth
    return x, pair_at


def ridge(x, y, main, keep_main=1.0, keep_pair=60.0):
    keep = np.full(x.shape[1], keep_pair)
    keep[:main] = keep_main
    keep[-1] = 0.01
    return np.linalg.solve(x.T @ x + np.diag(keep), x.T @ y)


def logistic(x, y, keep=1.0, steps=30):
    """y is 1, 0.5 or 0. Returns the weights and their standard errors."""
    w = np.zeros(x.shape[1])
    for _ in range(steps):
        p = 1 / (1 + np.exp(-x @ w))
        h = (x * (p * (1 - p))[:, None]).T @ x + keep * np.eye(x.shape[1])
        w += np.linalg.solve(h, x.T @ (y - p) - keep * w)
    return w, np.sqrt(np.diag(np.linalg.inv(h)))


def result(r):
    return (r["won"] + 1) / 2


def shooters():
    """The families whose DPS troops fight from a distance once grown."""
    rules = Path(__file__).resolve().parent.parent / "data" / "rules"
    units = json.loads((rules / "units.json").read_text())
    shops = list(json.loads((rules / "buildings.json").read_text())["workshops"].values())
    for path in (rules / "families").glob("*.json"):
        family = json.loads(path.read_text())
        units.update(family["units"])
        shops += family["workshops"].values()
    out = set()
    for w in shops:
        if w.get("role") == "dps":
            unit = w["root"]
            while w["tree"].get(unit):
                unit = w["tree"][unit][0]
            if units[unit]["reach_tiles"] > 1:
                out.update(w["families"])
    return out


def fights(rows, top_file, names):
    fams = families_of(rows)
    y = np.array([r["score"] for r in rows])
    order = np.random.default_rng(1).permutation(len(rows))
    test, train = order[: len(rows) // 5], order[len(rows) // 5 :]
    for pairs in (False, True):
        x, pair_at = design(rows, fams, pairs)
        w = ridge(x[train], y[train], len(fams))
        told = x[test] @ w
        right = np.mean(np.sign(told) == np.sign(y[test]))
        print("%s: explains %.0f%% of new fights' scores, names the winner of %.0f%%" % (
            "families and pairs" if pairs else "families alone",
            100 * (1 - np.mean((y[test] - told) ** 2) / np.var(y[test])), 100 * right))
    w = ridge(x, y, len(fams))
    pair_w = {p: w[i] for p, i in pair_at.items()}
    # A family's worth is what it adds with an average partner.
    worth = {f: w[i] + np.mean([v for p, v in pair_w.items() if f in p]) * 3 for i, f in enumerate(fams)}
    mean = np.mean(list(worth.values()))
    combos = list(itertools.combinations(fams, 4))
    rating = np.array([sum(w[fams.index(f)] for f in c) + sum(pair_w[p] for p in itertools.combinations(c, 2)) for c in combos])
    rating -= rating.mean()
    rated = dict(zip(combos, rating))
    # How often a lead in rating wins, from the fights themselves.
    lead = np.array([rated[tuple(r["a"])] - rated[tuple(r["b"])] for r in rows])
    slope, _ = logistic(lead[:, None], np.array([result(r) for r in rows]), 0.0)
    sample = rating[:: max(len(rating) // 1500, 1)]
    against_field = np.array([np.mean(1 / (1 + np.exp(-slope[0] * (v - sample)))) for v in rating])
    print("\n%d fights, %d combinations rated" % (len(rows), len(combos)))
    print("share of fights won against the field: " + "  ".join(
        "%d%%: %.0f%%" % (q, 100 * np.percentile(against_field, q)) for q in (0, 1, 5, 25, 50, 75, 95, 99, 100)))
    print("\nfamily: worth, by tier, wins of the loadouts with it, share of the best and worst 5% they are in")
    low, high = np.percentile(rating, [5, 95])
    by_tier = {}
    for t in sorted({r["tier"] for r in rows}):
        some = [r for r in rows if r["tier"] == t]
        xt, _ = design(some, fams, False)
        wt = ridge(xt, np.array([r["score"] for r in some]), len(fams))[: len(fams)]
        by_tier[t] = dict(zip(fams, wt - wt.mean()))
    won = defaultdict(list)
    for r in rows:
        for f in r["a"]:
            won[f].append(result(r))
        for f in r["b"]:
            won[f].append(1 - result(r))
    for f in sorted(fams, key=lambda f: -worth[f]):
        best = np.mean([f in c for c, v in rated.items() if v >= high])
        worst = np.mean([f in c for c, v in rated.items() if v <= low])
        print("  %-10s %+.3f  %s  won %.0f%%  best %.0f%%  worst %.0f%%" % (
            f, worth[f] - mean, " ".join("t%d %+.3f" % (t, by_tier[t][f]) for t in by_tier), 100 * np.mean(won[f]), 100 * best, 100 * worst))
    print("\npairs that do better or worse together than apart")
    for p, v in sorted(pair_w.items(), key=lambda kv: -kv[1])[:8] + sorted(pair_w.items(), key=lambda kv: kv[1])[:8]:
        print("  %+.3f %s" % (v, " + ".join(p)))
    line = np.argsort(-rating)
    print("\nbest and worst rated")
    for i in list(line[:10]) + list(line[-10:]):
        print("  %.0f%% %s" % (100 * against_field[i], ", ".join(combos[i])))
    if top_file:
        with open(top_file, "w") as f:
            json.dump([list(combos[i]) for i in list(line[:names]) + list(line[-names:])], f)


def matches(rows):
    fams = families_of(rows)
    print("%d matches, %.1f minutes on average, %d stopped at the limit" % (len(rows), np.mean([r["minutes"] for r in rows]), sum(r["judged"] for r in rows)))
    side = np.mean([result(r) if not r["swap"] else 1 - result(r) for r in rows])
    print("left side won %.0f%%" % (100 * side))
    painted = defaultdict(int)
    for r in rows:
        if r.get("style") == "pick":
            for p in r["painted"]:
                for b, n in p.items():
                    painted[b] += n
    x, _ = design(rows, fams, False)
    w, err = logistic(x, np.array([result(r) for r in rows]))
    w = w[: len(fams)] - w[: len(fams)].mean()
    by = defaultdict(lambda: defaultdict(list))
    for r in rows:
        for key, val in (("a", result(r)), ("b", 1 - result(r))):
            for f in r[key]:
                for k in ("all", r["style"], r["map"]):
                    by[f][k].append(val)
    keys = sorted({k for f in by.values() for k in f})
    print("family: chance to win with it and an average rest (give or take one standard error), then share won: " + ", ".join(keys))
    for i in np.argsort(-w):
        f = fams[i]
        chance = lambda v: 100 / (1 + np.exp(-v))
        print("  %-10s %.0f%% (%.0f-%.0f)  %s" % (f, chance(w[i]), chance(w[i] - err[i]), chance(w[i] + err[i]),
              "  ".join("%s %.0f%% of %d" % (k, 100 * np.mean(by[f][k]), len(by[f][k])) for k in keys)))
    ranged = shooters()
    count = defaultdict(list)
    for r in rows:
        count[len(ranged & set(r["a"]))].append(result(r))
        count[len(ranged & set(r["b"]))].append(1 - result(r))
    print("by how many families of the loadout have DPS troops that shoot: " + ", ".join(
        "%d won %.0f%% of %d" % (n, 100 * np.mean(v), len(v)) for n, v in sorted(count.items())))
    print("paintings the picking bots liked: " + ", ".join("%s %d" % kv for kv in sorted(painted.items(), key=lambda kv: -kv[1])[:20]))


def named(rows):
    by = defaultdict(list)
    for r in rows:
        by[tuple(r["a"])].append(result(r))
    for c, v in sorted(by.items(), key=lambda kv: -np.mean(kv[1])):
        print("  %.0f%% of %d  %s" % (100 * np.mean(v), len(v), ", ".join(c)))
    half = len(by) // 2
    print("the first %d in the file won %.0f%%, the last %d %.0f%%" % (
        half, 100 * np.mean([x for c in FIRST[:half] for x in by[c]]), half, 100 * np.mean([x for c in FIRST[half:] for x in by[c]])) if FIRST else "")


FIRST = []


def heroes(rows):
    none = {(r["side"], r["level"], r["army"], r["against_hero"]): r for r in rows if r["hero"] == ""}
    levels = sorted({r["level"] for r in rows})
    for side in ("melee", "ranged"):
        print("\n%s: army's score with the ability, less the same hero never casting, by hero level" % side)
        quiet = [r for r in none.values() if r["side"] == side]
        print("  a hero who never casts, against the army alone: " + "  ".join(
            "level %d wins %.0f%%" % (lv, 50 + 50 * np.mean([r["won"] for r in quiet if r["level"] == lv and not r["against_hero"]])) for lv in levels))
        table = []
        for kind in {r["hero"] for r in rows if r["side"] == side and r["hero"]}:
            mine = [r for r in rows if r["hero"] == kind]
            gain = {lv: [r["score"] - none[(side, lv, r["army"], r["against_hero"])]["score"] for r in mine if r["level"] == lv] for lv in levels}
            flat = [g for v in gain.values() for g in v]
            table.append((np.mean(flat), np.std(flat) / len(flat) ** 0.5, mine[0]["kind"], kind, [np.mean(gain[lv]) for lv in levels]))
        for m, e, kind, hero, per in sorted(table, reverse=True):
            print("  %-8s %+.3f (+-%.3f)  %s  %s" % (kind, m, e, " ".join("%+.2f" % v for v in per), hero))


def hero_matches(rows):
    print("heroes against none: won %.0f%% of %d, %.1f minutes, %.1f summoned, top level %.0f on average (highest %d)" % (
        100 * np.mean([result(r) for r in rows]), len(rows), np.mean([r["minutes"] for r in rows]), np.mean([r["hired"][0] for r in rows]),
        np.mean([r["top_level"][0] for r in rows]), max(r["top_level"][0] for r in rows)))
    by = defaultdict(list)
    for r in rows:
        for k in r["kinds"]:
            by[k].append(result(r))
    for k, v in sorted(by.items(), key=lambda kv: -np.mean(kv[1])):
        print("  with %-8s won %.0f%% of %d" % (k, 100 * np.mean(v), len(v)))


if __name__ == "__main__":
    paths = [a for a in sys.argv[2:] if not a.startswith("--")]
    flags = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--"))
    rows = rows_of(paths)
    if sys.argv[1] == "fights":
        fights(rows, flags.get("top"), int(flags.get("names", 12)))
    elif sys.argv[1] == "named":
        if "loadouts" in flags:
            FIRST = [tuple(c) for c in json.load(open(flags["loadouts"]))]
        named(rows)
    else:
        {"matches": matches, "heroes": heroes, "hero_matches": hero_matches}[sys.argv[1]](rows)
