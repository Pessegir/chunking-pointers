#!/usr/bin/env python3
"""Gaze-quality audit for r0013: residual offset, within-block drift, pupil coupling.

Read-only. Takes a directory of edf2asc conversions of the MAIN-PHASE EDFs and
reports, per participant: the residual gaze offset estimated from the ITI
fixation baselines, whether that offset grows within a block, and how strongly
apparent gaze position tracks pupil size.

    edf2asc -y -q -miss -32768 -p <out> data_r0013/sbj_61/MN61.edf
    python3 -I tools/auditGeometryDrift.py <out>

Why the ITI: the fixation circle and hexagon frame are on screen during the ITI,
so the median gaze in BASELINE_WINDOW_START -> TRIAL_END estimates that trial's
offset between reported and true gaze. It is an UPPER bound - v6x is free
viewing and ITI fixation is not enforced, so genuine looking-away inflates it.
The systematic ratio (mean vector / mean radius) separates bias from scatter:
1 = pure bias, 0 = pure scatter.

Findings this produced on sbj_51/61/62 are written up in
docs/SETUP_GEOMETRY_AND_DRIFT_AUDIT.md.
"""
import sys, os, math, statistics as st

# Measured with screenCal on the rig each participant ran on. NOT the tracker's
# own value: EEGBETADELLPC1 (sbj_62) reports 59.10 px/deg against 40.32 measured.
# Add a row per new participant.
PXDEG = {'51': 32.66, '61': 32.77, '62': 40.32}
CENTRE = (960.0, 540.0)
MISS = -32768.0
MIN_BASELINE_SAMPLES = 50          # 100 ms at 500 Hz


def parse(path):
    """Stream one ASC. Returns (per-trial dicts, drift-check times in seconds)."""
    trials, drifts = [], []
    block = t0 = tbase = None
    inbase, buf = False, []
    with open(path, 'r', errors='replace') as f:
        for line in f:
            if line[0].isdigit():
                if not inbase:
                    continue
                p = line.split()
                if len(p) < 7:
                    continue
                try:
                    xl, yl, pl, xr, yr, pr = (float(v) for v in p[1:7])
                except ValueError:
                    continue
                xs = [v for v in (xl, xr) if v > MISS + 1]
                ys = [v for v in (yl, yr) if v > MISS + 1]
                ps = [v for v in (pl, pr) if v > 0]
                if xs and ys:
                    buf.append((sum(xs) / len(xs), sum(ys) / len(ys),
                                sum(ps) / len(ps) if ps else float('nan')))
                continue
            if not line.startswith('MSG'):
                continue
            p = line.split()
            if len(p) < 3:
                continue
            t, key = float(p[1]), p[2]
            if t0 is None:
                t0 = t
            if key == 'BLOCK' and len(p) > 3:
                block = int(p[3])
            elif key == 'BASELINE_WINDOW_START':
                inbase, buf, tbase = True, [], t
            elif key == 'TRIAL_END':
                if inbase and len(buf) >= MIN_BASELINE_SAMPLES:
                    pup = [b[2] for b in buf if not math.isnan(b[2])]
                    trials.append(dict(
                        block=block, t=(tbase - t0) / 1000.0,
                        dx=st.median([b[0] for b in buf]) - CENTRE[0],
                        dy=st.median([b[1] for b in buf]) - CENTRE[1],
                        pupil=st.median(pup) if pup else float('nan')))
                inbase = False
            elif key == 'DRIFTCORRECT' and 'LEFT' in line:
                drifts.append((t - t0) / 1000.0)
    return trials, drifts


def ols(x, y):
    """Slope and Pearson r, without numpy."""
    n = len(x)
    if n < 3:
        return float('nan'), float('nan')
    mx, my = sum(x) / n, sum(y) / n
    sxx = sum((a - mx) ** 2 for a in x)
    syy = sum((c - my) ** 2 for c in y)
    if sxx == 0 or syy == 0:
        return float('nan'), float('nan')
    sxy = sum((a - mx) * (c - my) for a, c in zip(x, y))
    return sxy / sxx, sxy / math.sqrt(sxx * syy)


def tstat(v):
    if len(v) < 2:
        return float('nan')
    sd = st.stdev(v)
    return (sum(v) / len(v)) / (sd / math.sqrt(len(v))) if sd > 0 else float('nan')


def report(subj, path):
    trials, drifts = parse(path)
    k = PXDEG[subj]
    for tr in trials:
        tr['dxd'], tr['dyd'] = tr['dx'] / k, tr['dy'] / k
        tr['r'] = math.hypot(tr['dxd'], tr['dyd'])
    main = [t for t in trials if t['block'] is not None]
    if not main:
        print(f"sbj_{subj}: no main-phase trials found in {path}")
        return None

    mvx = sum(t['dxd'] for t in main) / len(main)
    mvy = sum(t['dyd'] for t in main) / len(main)
    mv = math.hypot(mvx, mvy)
    mean_r = sum(t['r'] for t in main) / len(main)
    print(f"\n{'=' * 78}\nsbj_{subj}  {len(main)} trials with a usable ITI baseline  "
          f"({k} px/deg)")
    print(f"  median radial offset {st.median([t['r'] for t in main]):5.2f} deg"
          f" | bias vector [{mvx:+.2f} {mvy:+.2f}] = {mv:.2f} deg"
          f" | systematic ratio {mv / mean_r:.2f}")
    print(f"  {100 * sum(t['r'] > 1.5 for t in main) / len(main):.0f}% of trials"
          f" beyond the 1.5 deg AOI radius")

    print(f"  {'blk':>4} {'n':>4} {'med r':>6} {'dx/min':>8} {'dy/min':>8}"
          f" {'first3rd':>9} {'last3rd':>8}")
    sx, sy, grew = [], [], []
    for b in sorted({t['block'] for t in main}):
        bt = sorted((t for t in main if t['block'] == b), key=lambda t: t['t'])
        tt = [(t['t'] - bt[0]['t']) / 60.0 for t in bt]
        bx, _ = ols(tt, [t['dxd'] for t in bt])
        by, _ = ols(tt, [t['dyd'] for t in bt])
        third = max(1, len(bt) // 3)
        f3 = st.median([t['r'] for t in bt[:third]])
        l3 = st.median([t['r'] for t in bt[-third:]])
        sx.append(bx); sy.append(by); grew.append(l3 - f3)
        print(f"  {b:>4} {len(bt):>4} {st.median([t['r'] for t in bt]):>6.2f}"
              f" {bx:>+8.3f} {by:>+8.3f} {f3:>9.2f} {l3:>8.2f}")
    print(f"  within-block slope  dx {sum(sx)/len(sx):+.3f} (t = {tstat(sx):+.2f})"
          f"   dy {sum(sy)/len(sy):+.3f} (t = {tstat(sy):+.2f}) deg/min")
    print(f"  last third - first third {sum(grew)/len(grew):+.3f} deg"
          f" (t = {tstat(grew):+.2f}, {sum(g > 0 for g in grew)}/{len(grew)} blocks grew)")
    wx, _ = ols([t['t'] / 60 for t in main], [t['dxd'] for t in main])
    wy, _ = ols([t['t'] / 60 for t in main], [t['dyd'] for t in main])
    print(f"  whole-session slope dx {wx:+.3f}  dy {wy:+.3f} deg/min")

    # Pupil -> apparent gaze, block-mean centred so slow drift cannot produce it.
    xs, ys, ps = [], [], []
    for b in sorted({t['block'] for t in main}):
        bt = [t for t in main if t['block'] == b and not math.isnan(t['pupil'])]
        if len(bt) < 5:
            continue
        mp = sum(t['pupil'] for t in bt) / len(bt)
        mdx = sum(t['dxd'] for t in bt) / len(bt)
        mdy = sum(t['dyd'] for t in bt) / len(bt)
        for t in bt:
            ps.append(t['pupil'] - mp)
            xs.append(t['dxd'] - mdx)
            ys.append(t['dyd'] - mdy)
    if ps:
        bpx, rpx = ols(ps, xs)
        bpy, rpy = ols(ps, ys)
        psd = st.stdev(ps)
        print(f"  pupil -> gaze (within block, n = {len(ps)}):"
              f" dx r = {rpx:+.2f}, dy r = {rpy:+.2f}"
              f" | {abs(bpx) * psd:.2f} deg h / {abs(bpy) * psd:.2f} deg v per SD of pupil")
    if drifts:
        print(f"  drift checks at {', '.join(f'{d:.0f}s' for d in drifts)}")
    return grew


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    ascdir = sys.argv[1]
    subs = sys.argv[2:] or sorted(PXDEG)
    allgrew = []
    for s in subs:
        p = os.path.join(ascdir, f"MN{s}.asc")
        if not os.path.exists(p):
            print(f"sbj_{s}: {p} not found - convert it first")
            continue
        g = report(s, p)
        if g:
            allgrew += g
    if len(allgrew) > 3:
        print(f"\n{'=' * 78}\nPOOLED over {len(allgrew)} blocks: offset grows"
              f" {sum(allgrew)/len(allgrew):+.3f} deg from the first third of a block"
              f" to the last (t = {tstat(allgrew):+.2f})")
