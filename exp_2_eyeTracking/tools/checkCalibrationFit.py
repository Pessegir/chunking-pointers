#!/usr/bin/env python3
"""Is a poor validation a removable offset, or a broken mapping? Read-only.

The session sheet (tools/dataQualityLog.py) says *how big* the validation error
was. This says *what shape* it has, from the per-point `VALIDATE` records the
tracker writes into the EDF for all nine HV9 points:

  * error by screen zone - centre / edge / corner. An error that grows toward
    the corners means the calibrated field is too large for the tracker's range.
    An error that is worst at the CENTRE means the whole pupil-CR mapping is bad,
    which is a camera-geometry problem, not a display-size problem.
  * uniformity = |mean offset vector| / mean offset magnitude, over the nine
    points. Near 1, all nine points are displaced the same way: a single
    translation (a drift correction, or a post-hoc shift) removes most of it.
    Near 0, the points disagree in direction and no offset can fix it.

Where the stimuli sit matters for reading this: the hexagon has a 183 px radius,
so every item is ~5 deg from centre and ~2.4 deg INSIDE the nearest validation
point. The centre column is therefore the number that governs AOI scoring, and
the corner column is nearly irrelevant to it.

    python3 -I tools/checkCalibrationFit.py                   # all subjects
    python3 -I tools/checkCalibrationFit.py 63 64

Needs the events-only conversions that dataQualityLog.py caches under
tempdir/r0013_quality/; run that first, or this will make them itself.
"""
import os
import re
import sys
import glob
import math
import tempfile
import subprocess
import statistics as st

HEX_RADIUS_PX = 183.0
CENTRE_TOL_PX = 150.0            # how close to (960,540) counts as "centre"
RX_POINT = re.compile(r"VALIDATE \S+ \d*POINT (\d+)\s+(LEFT|RIGHT)\s+at (\d+),(\d+)\s+"
                      r"OFFSET ([-\d.]+) deg\.\s+([-\d.]+),([-\d.]+) pix")
RX_SUMMARY = re.compile(r"!CAL VALIDATION \S+ \S+\s+(LEFT|RIGHT)\s+(GOOD|FAIR|POOR)")


def paths():
    tools = os.path.dirname(os.path.abspath(__file__))
    exp = os.path.dirname(tools)
    return exp, os.path.join(exp, 'data_r0013')


def edf2asc():
    for c in [os.path.join(os.path.expanduser('~'), '.local', 'opt', 'eyelink', 'root', 'usr', 'bin', 'edf2asc'),
              os.path.join(os.path.expanduser('~'), '.local', 'bin', 'edf2asc'),
              '/usr/bin/edf2asc']:
        if os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    raise SystemExit('edf2asc not found')


def events_asc(edf, cache, exe):
    asc = os.path.join(cache, os.path.basename(edf)[:-4] + '_e.asc')
    if os.path.isfile(asc) and os.path.getmtime(asc) >= os.path.getmtime(edf):
        return asc
    r = subprocess.run([exe, '-y', '-q', '-e', edf, asc], capture_output=True, text=True)
    return asc if r.returncode == 0 and os.path.isfile(asc) else None


def parse(asc):
    """Validation runs. The tracker writes the `!CAL VALIDATION` summary line
    FIRST and then its nine `VALIDATE ... POINT` lines, so a summary opens a run
    and the following point lines for that eye belong to it, until the next
    summary for the same eye. Do NOT key on the timestamp: on Host 6.14
    (sbj_62's rig) the nine points straddle a millisecond boundary, which splits
    one validation into a 1-point and an 8-point run."""
    runs, blocks = [], []
    open_run = {}
    for line in open(asc, errors='replace'):
        if not line.startswith('MSG'):
            continue
        p = line.split()
        if len(p) < 3:
            continue
        t = float(p[1])
        if p[2] == 'BLOCK_START':
            blocks.append(t)
            continue
        m = RX_POINT.search(line)
        if m:
            i, eye, x, y, deg, dx, dy = m.groups()
            r = open_run.get(eye)
            if r is not None:
                r['pts'].append(dict(x=float(x), y=float(y), deg=float(deg),
                                     dx=float(dx), dy=float(dy)))
            continue
        m = RX_SUMMARY.search(line)
        if m:
            eye, grade = m.group(1), m.group(2)
            r = dict(t=t, eye=eye, grade=grade, pts=[])
            runs.append(r)
            open_run[eye] = r
    return runs, blocks


def zone(x, y):
    cx = abs(x - 960.0) > CENTRE_TOL_PX
    cy = abs(y - 540.0) > CENTRE_TOL_PX
    if not cx and not cy:
        return 'centre'
    return 'corner' if (cx and cy) else 'edge'


def in_force(runs, blocks, min_points=7):
    """The validation in effect for each block: the last COMPLETE one recorded
    between that BLOCK_START and the next, per eye. Done per eye because the two
    eyes' summaries carry slightly different timestamps, and `min_points` skips
    the single-point re-checks the operator sometimes does on top."""
    keep = []
    for eye in sorted(set(r['eye'] for r in runs)):
        mine = [r for r in runs if r['eye'] == eye and len(r['pts']) >= min_points]
        for i, bt in enumerate(blocks):
            nxt = blocks[i + 1] if i + 1 < len(blocks) else float('inf')
            cand = [r for r in mine if bt <= r['t'] < nxt]
            if cand:
                keep.append(max(cand, key=lambda r: r['t']))
    return keep


def main(argv):
    wanted = set(argv[1:])
    exp, data = paths()
    exe = edf2asc()
    cache = os.path.join(tempfile.gettempdir(), 'r0013_quality')
    os.makedirs(cache, exist_ok=True)

    print('Validation error by screen zone, over the validations IN FORCE for a block.')
    print('Items sit ~5 deg from centre, well inside the nearest validation point, so')
    print('the CENTRE column is the one that governs AOI scoring.\n')
    print('%-5s %-6s %-5s %8s %8s %8s   %10s  %s'
          % ('sbj', 'eye', 'n', 'centre', 'edge', 'corner', 'uniformity', 'what it is'))
    print('-' * 100)

    for folder in sorted(glob.glob(os.path.join(data, 'sbj_*'))):
        name = os.path.basename(folder)
        if not re.fullmatch(r'sbj_\d+', name) or not os.path.isdir(folder):
            continue
        sid = name.split('_')[1]
        if wanted and sid not in wanted:
            continue
        edf = os.path.join(folder, 'MN%s.edf' % sid)
        if not os.path.isfile(edf):
            continue
        asc = events_asc(edf, cache, exe)
        if asc is None:
            continue
        runs, blocks = parse(asc)
        keep = in_force(runs, blocks)
        byeye = {}
        for r in keep:
            byeye.setdefault(r['eye'], []).append(r)
        for eye, rs in sorted(byeye.items()):
            z = {'centre': [], 'edge': [], 'corner': []}
            unif = []
            for r in rs:
                for p in r['pts']:
                    z[zone(p['x'], p['y'])].append(p['deg'])
                mv = math.hypot(st.mean([p['dx'] for p in r['pts']]),
                                st.mean([p['dy'] for p in r['pts']]))
                mr = st.mean([math.hypot(p['dx'], p['dy']) for p in r['pts']])
                if mr:
                    unif.append(mv / mr)
            u = st.mean(unif) if unif else float('nan')
            if u > 0.6:
                what = 'mostly a uniform shift - a drift correction removes most of it'
            elif u > 0.4:
                what = 'part shift, part distortion'
            else:
                what = 'DISTORTED - the nine points disagree in direction; no offset fixes it'
            def f(v):
                return '%8.2f' % st.mean(v) if v else '%8s' % '--'
            print('%-5s %-6s %-5d %s %s %s   %10.2f  %s'
                  % (sid, eye, len(rs), f(z['centre']), f(z['edge']), f(z['corner']), u, what))


if __name__ == '__main__':
    main(sys.argv)
