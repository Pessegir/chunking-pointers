#!/usr/bin/env python3
"""r0013 main-phase behaviour by design cell. Read-only.

    python3 -I tools/behaviourByCondition.py              # every sbj_<ID> found
    python3 -I tools/behaviourByCondition.py 51 61 62     # just these
    python3 -I tools/behaviourByCondition.py --exclude 63 # drop one, and say so

Prints the tables in docs/BEHAVIOURAL_RESULTS_N5.md and writes the per-cell
numbers to analysis/results/behaviour_by_cell.csv.

Two things this encodes so they are not re-derived each time:

1. The probed colour is always the LAST cued position, so "the probed item is a
   chunk member" is SecondCueTarget == 1, not FirstCueTarget.
2. Pooled over all two-cue cells, 67% are within-set, so a pooled within-vs-
   across contrast is confounded with a rational strategy. Inside the 6-colour
   displays it is 50/50. Every contrast here stays inside one display type.

Summaries are the MEDIAN within a participant (over ~30 trials, where the error
distribution is a skewed mixture and a trial-level mean is dragged by guesses)
and the MEAN across participants (where N is 4-5, so a median would be one
person's number). Per-participant values are always printed beside the mean.

The error distribution is a mixture of remembered and guessed trials, so each
condition is split into ACCESS (|error| < 60 deg, chance 33%) and PRECISION
GIVEN ACCESS (median |error| on those trials). That split is the point: holistic
access predicts an effect on whether the set becomes available, not on how
finely each colour in it is stored.
"""
import csv
import os
import re
import sys
import math
import glob
import statistics as st

CUT_DEG = 60.0          # |error| below this counts as "the item was accessed"
TOLERANCE_DEG = 30.0    # the experiment's own feedback/scoring tolerance

CELL = {
    (1, 1, 1, 1, 0): "A1", (1, 1, 2, 2, 0): "A2", (1, 2, 1, 1, 1): "A3",
    (1, 2, 2, 2, 1): "A4", (1, 2, 1, 2, 2): "A5", (1, 2, 2, 1, 2): "A6",
    (2, 1, 1, 1, 0): "B1", (2, 2, 1, 1, 1): "B2", (3, 1, 2, 2, 0): "C1",
    (3, 2, 2, 2, 1): "C2",
}
LABEL = {
    "A1": "6col 1cue -> chunk",            "A2": "6col 1cue -> nonchunk",
    "A3": "6col 2cue chunk>chunk  WITHIN", "A4": "6col 2cue non>non      WITHIN",
    "A5": "6col 2cue chunk>non    ACROSS", "A6": "6col 2cue non>chunk    ACROSS",
    "B1": "chunk-only 1cue",               "B2": "chunk-only 2cue WITHIN",
    "C1": "nonchunk-only 1cue",            "C2": "nonchunk-only 2cue WITHIN",
}
ORDER = ["A1", "A2", "A3", "A4", "A5", "A6", "B1", "B2", "C1", "C2"]
CHUNK_6 = {"A1", "A3", "A6"}      # 6-colour, probed item is a chunk member
NON_6 = {"A2", "A4", "A5"}        # 6-colour, probed item is not
CHUNK_3 = {"B1", "B2"}
NON_3 = {"C1", "C2"}


def paths():
    tools = os.path.dirname(os.path.abspath(__file__))
    exp = os.path.dirname(tools)
    return exp, os.path.join(exp, "data_r0013"), os.path.join(exp, "analysis", "results")


def load(folder, sid):
    f = os.path.join(folder, "sbj_%s_total.csv" % sid)
    rows = []
    if not os.path.isfile(f):
        return rows
    for r in csv.DictReader(open(f)):
        try:
            he = float(r["HueErrorDeg"])
        except (ValueError, TypeError, KeyError):
            continue
        if he != he:                      # NaN: no response, or a non-wheel mode
            continue
        key = (int(float(r["EncodingType"])), int(float(r["CueCount"])),
               int(float(r["FirstCueTarget"])), int(float(r["SecondCueTarget"])),
               int(float(r["TransitionType"])))
        rows.append(dict(cell=CELL.get(key, "?"), ae=abs(he), rt=float(r["RT"]),
                         enc=int(float(r["EncodingType"])),
                         ncue=int(float(r["CueCount"])),
                         trans=int(float(r["TransitionType"]))))
    return rows


def med(rows, cells):
    v = [r["ae"] for r in rows if r["cell"] in cells]
    return st.median(v) if v else float("nan")


def access(rows, cells, cut=CUT_DEG):
    v = [r["ae"] for r in rows if r["cell"] in cells]
    return 100.0 * sum(1 for x in v if x < cut) / len(v) if v else float("nan")


def precision(rows, cells, cut=CUT_DEG):
    v = [r["ae"] for r in rows if r["cell"] in cells and r["ae"] < cut]
    return st.median(v) if v else float("nan")


def tol(rows, cells):
    v = [r["ae"] for r in rows if r["cell"] in cells]
    return 100.0 * sum(1 for x in v if x <= TOLERANCE_DEG) / len(v) if v else float("nan")


def rt(rows, cells):
    v = [r["rt"] for r in rows if r["cell"] in cells]
    return st.median(v) if v else float("nan")


def signtest(d):
    """One-tailed exact sign test on per-participant differences."""
    n = len(d)
    pos = sum(1 for x in d if x > 0)
    k = max(pos, n - pos)
    p = sum(math.comb(n, i) for i in range(k, n + 1)) / 2.0 ** n
    return pos, p


def main(argv):
    args = argv[1:]
    excluded = set()
    if "--exclude" in args:
        k = args.index("--exclude")
        excluded = set(args[k + 1:])
        args = args[:k]
    wanted = set(args)
    exp, data, res = paths()
    subs = []
    for p in sorted(glob.glob(os.path.join(data, "sbj_*"))):
        name = os.path.basename(p)
        m = re.fullmatch(r"sbj_(\d+)", name)
        if not m or not os.path.isdir(p):
            continue
        sid = m.group(1)
        if wanted and sid not in wanted:
            continue
        if sid in excluded:
            continue
        rows = load(p, sid)
        if rows:
            subs.append((sid, rows))
    if not subs:
        raise SystemExit("no participants found under %s" % data)
    SUBS = [s for s, _ in subs]
    D = dict(subs)
    if excluded:
        print("EXCLUDED BY REQUEST: %s  - say so wherever these numbers are shown"
              % ", ".join("sbj_" + e for e in sorted(excluded)))

    def table(title, spec):
        print("\n" + "=" * 100)
        print(title)
        print("=" * 100)
        print("%-46s%s %8s %6s" % ("", "".join("  sbj_%s" % s for s in SUBS), "mean", "SEM"))
        print("-" * 100)
        for name, fn in spec:
            vals = [fn(D[s]) for s in SUBS]
            sem = (st.stdev(vals) / len(vals) ** 0.5) if len(vals) > 1 else float("nan")
            print("%-46s%s %8.1f %6.1f"
                  % (name, "".join("%8.1f" % v for v in vals), st.mean(vals), sem))

    # ---- base rates, the confound check
    print("=" * 100)
    print("BASE RATES - why only within-display-type contrasts are used")
    print("=" * 100)
    for s in SUBS:
        tw = [r for r in D[s] if r["ncue"] == 2]
        t1 = [r for r in tw if r["enc"] == 1]
        w, a = sum(1 for r in tw if r["trans"] == 1), sum(1 for r in tw if r["trans"] == 2)
        w1, a1 = sum(1 for r in t1 if r["trans"] == 1), sum(1 for r in t1 if r["trans"] == 2)
        print("sbj_%s  all two-cue %3d within / %3d across (%2.0f%%)   "
              "6-colour only %2d / %2d (%2.0f%%)"
              % (s, w, a, 100.0 * w / (w + a), w1, a1, 100.0 * w1 / (w1 + a1)))

    table("MEDIAN ABSOLUTE HUE ERROR PER CELL (deg)",
          [(c + "  " + LABEL[c], (lambda c: lambda r: med(r, {c}))(c)) for c in ORDER])

    table("THE CHUNK ADVANTAGE - same 6-colour display, load matched", [
        ("access %, probed CHUNK", lambda r: access(r, CHUNK_6)),
        ("access %, probed NON-CHUNK", lambda r: access(r, NON_6)),
        ("median error, probed CHUNK", lambda r: med(r, CHUNK_6)),
        ("median error, probed NON-CHUNK", lambda r: med(r, NON_6)),
        ("within %.0f deg tolerance, CHUNK" % TOLERANCE_DEG, lambda r: tol(r, CHUNK_6)),
        ("within %.0f deg tolerance, NON-CHUNK" % TOLERANCE_DEG, lambda r: tol(r, NON_6)),
    ])

    table("THE CHUNK ADVANTAGE - single-triplet displays (3 colours)", [
        ("access %, chunk only", lambda r: access(r, CHUNK_3)),
        ("access %, non-chunk only", lambda r: access(r, NON_3)),
        ("median error, chunk only", lambda r: med(r, CHUNK_3)),
        ("median error, non-chunk only", lambda r: med(r, NON_3)),
    ])

    table("ACCESS vs PRECISION - where the advantage lives (6-colour)", [
        ("access %, CHUNK", lambda r: access(r, CHUNK_6)),
        ("access %, NON-CHUNK", lambda r: access(r, NON_6)),
        ("precision given access, CHUNK (deg)", lambda r: precision(r, CHUNK_6)),
        ("precision given access, NON-CHUNK (deg)", lambda r: precision(r, NON_6)),
    ])

    table("HOLISTIC ACCESS - does the first cue's location matter? (6-col, 2-cue, 50/50)", [
        ("access %, A3 chunk, first cue INSIDE", lambda r: access(r, {"A3"})),
        ("access %, A6 chunk, first cue OUTSIDE", lambda r: access(r, {"A6"})),
        ("median error, A3", lambda r: med(r, {"A3"})),
        ("median error, A6", lambda r: med(r, {"A6"})),
        ("access %, A4 non-chunk, first cue INSIDE", lambda r: access(r, {"A4"})),
        ("access %, A5 non-chunk, first cue OUTSIDE", lambda r: access(r, {"A5"})),
    ])

    table("MEDIAN RT (s)", [
        ("probed CHUNK, 6-colour", lambda r: rt(r, CHUNK_6)),
        ("probed NON-CHUNK, 6-colour", lambda r: rt(r, NON_6)),
    ])

    # ---- inferentials
    print("\n" + "=" * 100)
    print("PER-PARTICIPANT DIFFERENCES, mean over %d, one-tailed exact sign test" % len(SUBS))
    print("(with N = %d the smallest achievable p is %.3f)" % (len(SUBS), 1.0 / 2 ** len(SUBS)))
    print("=" * 100)
    contrasts = [
        ("access: chunk - nonchunk, 6-colour", "pts",
         lambda r: access(r, CHUNK_6) - access(r, NON_6)),
        ("access: chunk - nonchunk, two-cue 6-colour", "pts",
         lambda r: access(r, {"A3", "A6"}) - access(r, {"A4", "A5"})),
        ("access: chunk - nonchunk, load-3 single-set", "pts",
         lambda r: access(r, CHUNK_3) - access(r, NON_3)),
        ("error: nonchunk - chunk, 6-colour", "deg",
         lambda r: med(r, NON_6) - med(r, CHUNK_6)),
        ("error: nonchunk - chunk, load-3", "deg",
         lambda r: med(r, NON_3) - med(r, CHUNK_3)),
        ("precision given access: nonchunk - chunk", "deg",
         lambda r: precision(r, NON_6) - precision(r, CHUNK_6)),
        ("access: A3 inside - A6 outside (chunk probed)", "pts",
         lambda r: access(r, {"A3"}) - access(r, {"A6"})),
        ("error:  A3 - A6 (chunk probed)", "deg",
         lambda r: med(r, {"A3"}) - med(r, {"A6"})),
        ("access: A4 inside - A5 outside (nonchunk probed)", "pts",
         lambda r: access(r, {"A4"}) - access(r, {"A5"})),
        ("interaction in access (nonchunk - chunk benefit)", "pts",
         lambda r: (access(r, {"A4"}) - access(r, {"A5"}))
                   - (access(r, {"A3"}) - access(r, {"A6"}))),
    ]
    for name, unit, fn in contrasts:
        d = [fn(D[s]) for s in SUBS]
        m, sd = st.mean(d), (st.stdev(d) if len(d) > 1 else float("nan"))
        pos, p = signtest(d)
        print("%-50s %+7.1f %-4s SD %5.1f  dz %5.2f  %d/%d  p=%.3f"
              % (name, m, unit, sd, (m / sd if sd else float("inf")), pos, len(d), p))

    # ---- robustness of the cut
    print("\n" + "=" * 100)
    print("ROBUSTNESS of the access cut-off")
    print("=" * 100)
    print("%-6s %-8s %-24s %-24s %s" % ("cut", "chance", "chunk-non 6col", "chunk-non load3", "A3-A6"))
    for cut in (45.0, 60.0, 75.0, 90.0):
        def f(cells_a, cells_b):
            d = [access(D[s], cells_a, cut) - access(D[s], cells_b, cut) for s in SUBS]
            return "%+5.1f pts %d/%d" % (st.mean(d), sum(1 for x in d if x > 0), len(d))
        print("%-6.0f %-8s %-24s %-24s %s"
              % (cut, "%.0f%%" % (100 * 2 * cut / 360), f(CHUNK_6, NON_6),
                 f(CHUNK_3, NON_3), f({"A3"}, {"A6"})))

    # ---- CSV
    os.makedirs(res, exist_ok=True)
    out = os.path.join(res, "behaviour_by_cell.csv")
    with open(out, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["subject", "cell", "label", "n", "median_abs_error_deg",
                    "access_pct", "precision_given_access_deg",
                    "within_tolerance_pct", "median_rt_s"])
        for s in SUBS:
            for c in ORDER:
                n = sum(1 for r in D[s] if r["cell"] == c)
                w.writerow([s, c, LABEL[c], n,
                            "%.2f" % med(D[s], {c}), "%.1f" % access(D[s], {c}),
                            "%.2f" % precision(D[s], {c}), "%.1f" % tol(D[s], {c}),
                            "%.3f" % rt(D[s], {c})])
    print("\nwrote %s" % out)


if __name__ == "__main__":
    main(sys.argv)
