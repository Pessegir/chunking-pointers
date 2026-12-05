#!/usr/bin/env python3
"""Reimplementation of the Mental Games (EEG) drift metric on r0013 data.

Lets the two studies be compared on the SAME measure. Mirrors
docs/Eye Tracker-2026_efsane/.../Plot_FixationOverTrials.m:

  * per trial, the median gaze in a pre-stimulus fixation window;
  * expressed in degrees from screen centre, x and y separately, y flipped
    so that up is positive;
  * a running median over 21 trials, the session median, +/- 1 deg bands;
  * the variance decomposition
        localSD   = std(diff(b)) / sqrt(2)      trial-to-trial noise
        totalSD   = std(b)                      all across-trial variance
        driftShare= 1 - (localSD/totalSD)^2     share attributable to drift

Two deliberate changes from the original, both noted in the report:
  1. driftSD = sqrt(max(0, totalSD^2 - localSD^2)) is reported as well, because
     a share is not a magnitude: a very steady participant can show a high
     share with a negligible absolute drift.
  2. diff() is taken only WITHIN contiguous runs of accepted trials and within
     a block, so an excluded trial or a between-block break does not enter as
     a trial-to-trial difference (which inflates localSD and therefore hides
     drift).

Window: 200 ms before ENCODING_ONSET, the end of the 500 ms trial-fixation
period, when a fixation point is on screen. This is the closest analogue to the
EEG study's [-200 0] pre-stimulus baseline. The ITI window used by
tools/plotDriftFigures.py is reported alongside for contrast: it is free
viewing, so it is an upper bound and is NOT comparable to an EEG study that
enforces fixation.

    python3 -I tools/compareDriftMetric.py <ascdir> [outdir]
"""
import sys, os, math
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D

CAL = {'51': dict(pxmm=3.2827, dist=57.0), '61': dict(pxmm=3.2944, dist=57.0),
       '62': dict(pxmm=3.6098, dist=64.0)}
CENTRE = (960.0, 540.0)
RUNWIN = 21
BASE_MS = 200.0            # her fix_baseline_ms = [-200 0]
MIN_SAMP = 50
TRIALS_PER_BLOCK = 42

BLUE, ORANGE, GREY = '#3366cc', '#d9661a', '#999999'
SUBJ_COL = {'51': '#4a3aa7', '61': '#008300', '62': '#e34948'}
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 7.5,
                     'axes.linewidth': 0.6, 'figure.facecolor': 'white',
                     'axes.facecolor': 'white', 'savefig.dpi': 200})


def tidy(ax):
    ax.spines['top'].set_visible(False)
    ax.spines['right'].set_visible(False)
    ax.tick_params(length=2.5, width=0.6)


def parse(path):
    """Per-trial medians for two windows: pre-encoding fixation, and the ITI."""
    out = []
    block = None
    seen = {}
    cur = {}
    mode, buf = None, []
    enc_t = None
    pend = None
    with open(path, 'r', errors='replace') as f:
        for line in f:
            if line[0].isdigit():
                if mode is None:
                    continue
                p = line.split()
                if len(p) < 7:
                    continue
                try:
                    xl, yl, _, xr, yr, _ = (float(v) for v in p[1:7])
                except ValueError:
                    continue
                xs = [v for v in (xl, xr) if math.isfinite(v)]
                ys = [v for v in (yl, yr) if math.isfinite(v)]
                buf.append((float(p[0]),
                            sum(xs)/len(xs) if xs else float('nan'),
                            sum(ys)/len(ys) if ys else float('nan')))
                continue
            if not line.startswith('MSG'):
                continue
            p = line.split()
            if len(p) < 3:
                continue
            t, key = float(p[1]), p[2]
            if key == 'BLOCK' and len(p) > 3:
                block = int(p[3])
            elif key == 'TRIALFIX_ONSET':
                mode, buf = 'fix', []
            elif key == 'ENCODING_ONSET':
                if mode == 'fix':
                    w = [b for b in buf if b[0] >= t - BASE_MS]
                    ok = [b for b in w if math.isfinite(b[1])]
                    # her min_valid_fraction = 0.80
                    if w and len(ok) / len(w) >= 0.80 and len(ok) >= MIN_SAMP // 2:
                        cur['fx'] = float(np.median([b[1] for b in ok]))
                        cur['fy'] = float(np.median([b[2] for b in ok]))
                mode, buf = None, []
            elif key == 'BASELINE_WINDOW_START':
                mode, buf = 'iti', []
            elif key == 'TRIAL_END':
                if mode == 'iti':
                    # No valid-fraction rule here: the ITI is this design's
                    # designated blink/rest window, so her 0.80 criterion -
                    # which she applies to an analysis window - would throw out
                    # half of it. Same rule as tools/plotDriftFigures.py.
                    ok = [b for b in buf if math.isfinite(b[1])]
                    if len(ok) >= MIN_SAMP:
                        cur['ix'] = float(np.median([b[1] for b in ok]))
                        cur['iy'] = float(np.median([b[2] for b in ok]))
                    cur['hadITI'] = True
                mode, buf = None, []
                # Main-phase trials only. The luminance-control block runs
                # AFTER the six main blocks and reuses encoding_main verbatim,
                # so it emits the same markers while BLOCK stays at 6. Counting
                # trials within each block and keeping the first
                # TRIALS_PER_BLOCK of each is what separates them - without
                # this the control block appears as a drift at the end of the
                # session.
                if block is not None and cur.get('hadITI'):
                    seen[block] = seen.get(block, 0) + 1
                    if seen[block] <= TRIALS_PER_BLOCK:
                        cur['block'] = block
                        cur['inblock'] = seen[block]
                        out.append(cur)
                cur = {}
    return out


def to_deg(trials, subj, key):
    """Her conversion: degrees per pixel at the centre, y flipped (up = +)."""
    c = CAL[subj]
    dpp = math.degrees(math.atan((1.0 / c['pxmm']) / (c['dist'] * 10.0)))
    idx, bx, by, blk = [], [], [], []
    for i, tr in enumerate(trials):
        if key + 'x' not in tr:
            continue
        idx.append(i + 1)
        bx.append((tr[key + 'x'] - CENTRE[0]) * dpp)
        by.append(-(tr[key + 'y'] - CENTRE[1]) * dpp)
        blk.append(tr['block'])
    return (np.array(idx), np.array(bx), np.array(by), np.array(blk), dpp)


def _sd(v, robust):
    """SD, or a robust equivalent (1.4826 x MAD) that heavy tails cannot inflate."""
    v = np.asarray(v, float)
    if not robust:
        return float(np.std(v, ddof=1))
    return float(1.4826 * np.median(np.abs(v - np.median(v))))


def decompose(idx, v, blk, robust=False):
    """totalSD, localSD, driftShare, driftSD - diffs within contiguous runs only."""
    total = _sd(v, robust)
    d = [v[i+1] - v[i] for i in range(len(v) - 1)
         if idx[i+1] == idx[i] + 1 and blk[i+1] == blk[i]]
    if len(d) < 5 or total <= 0:
        return total, float('nan'), float('nan'), float('nan'), 0
    local = _sd(d, robust) / math.sqrt(2)
    share = 1 - (local / total) ** 2
    drift = math.sqrt(max(0.0, total ** 2 - local ** 2))
    return total, local, share, drift, len(d)


def runmed(v, w):
    h = w // 2
    return np.array([np.median(v[max(0, i-h):min(len(v), i+h+1)]) for i in range(len(v))])


def fig_overtrials(D, outfile):
    subs = list(D)
    fig, axes = plt.subplots(2, len(subs), figsize=(7.4, 4.0), constrained_layout=True)
    for j, s in enumerate(subs):
        idx, bx, by, blk, _ = D[s]['fix']
        for r, (v, col, lab) in enumerate(((bx, BLUE, 'x (deg, right = +)'),
                                           (by, ORANGE, 'y (deg, up = +)'))):
            ax = axes[r, j]
            med = float(np.median(v))
            for b in np.unique(blk)[1:]:
                ax.axvline(idx[np.argmax(blk == b)], color='#e4e3df', lw=0.7, zorder=0)
            ax.axhline(0, color=GREY, lw=0.7, zorder=1)
            ax.scatter(idx, v, s=5, color=col, alpha=0.30, lw=0, zorder=2)
            ax.plot(idx, runmed(v, RUNWIN), color=col, lw=1.5, zorder=4)
            ax.axhline(med, color='k', ls='--', lw=0.8, zorder=3)
            ax.axhline(med + 1, color='#cc3333', ls=':', lw=0.8, zorder=3)
            ax.axhline(med - 1, color='#cc3333', ls=':', lw=0.8, zorder=3)
            ax.annotate(f'session median {med:+.2f}°', xy=(0.015, 0.03),
                        xycoords='axes fraction', fontsize=6.4, color='#444')
            tidy(ax)
            ax.set_ylim(-2.2, 2.2)
            ax.set_xlim(1, idx.max())
            if j == 0:
                ax.set_ylabel(lab)
            if r == 1:
                ax.set_xlabel('trial')
            if r == 0:
                ax.set_title(f'sbj_{s}', pad=3, color=SUBJ_COL[s])
    h = [Line2D([0], [0], color=GREY, lw=0.7), Line2D([0], [0], color='k', ls='--', lw=0.8),
         Line2D([0], [0], color='#cc3333', ls=':', lw=0.8),
         Line2D([0], [0], color='#e4e3df', lw=1.2)]
    fig.legend(h, ['screen centre', 'session median', '±1° around it',
                   'block boundary (recalibration)'],
               loc='outside lower center', ncol=4, frameon=False, fontsize=7)
    fig.suptitle('Baseline fixation per trial, 200 ms before encoding — the EEG study\'s '
                 'measure applied to r0013\nRunning median over 21 trials, as in the original.',
                 fontsize=8)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def fig_share(D, outfile):
    subs = list(D)
    fig, axes = plt.subplots(1, 3, figsize=(7.4, 2.5), constrained_layout=True)
    w, xs = 0.35, np.arange(len(subs))
    for ax, key, name in ((axes[0], 'fix', 'pre-encoding fixation'),
                          (axes[1], 'iti', 'inter-trial interval (free viewing)')):
        tot = [D[s][key + '_rob'][0][0] for s in subs]
        loc = [D[s][key + '_rob'][0][1] for s in subs]
        ax.bar(xs - w/2, tot, w, color='#8a8984', label='total SD')
        ax.bar(xs + w/2, loc, w, color='#2a78d6', label='local (trial-to-trial) SD')
        ax.set_xticks(xs); ax.set_xticklabels([f'sbj_{s}' for s in subs])
        tidy(ax); ax.set_ylim(0, 1.0)
        ax.set_ylabel('horizontal SD (deg)')
        ax.set_title(name, pad=3, fontsize=7.5)
        ax.legend(frameon=False, fontsize=6.5)
    ax = axes[2]
    for k, (key, mk) in enumerate((('fix', 'o'), ('iti', 's'))):
        dr = [D[s][key + '_rob'][0][3] for s in subs]
        ax.plot(xs, dr, marker=mk, ms=5, lw=1.2, mew=0,
                color=['#2a78d6', '#eb6834'][k],
                label=['pre-encoding fixation', 'ITI (free viewing)'][k])
    ax.axhline(0.5, color='#cc3333', ls=':', lw=0.9)
    ax.annotate('tracker accuracy spec, 0.25–0.5°', xy=(0.03, 0.52),
                xycoords=('axes fraction', 'data'), fontsize=6.3, color='#cc3333')
    ax.set_xticks(xs); ax.set_xticklabels([f'sbj_{s}' for s in subs])
    tidy(ax); ax.set_ylim(0, 1.0)
    ax.set_ylabel('drift SD, horizontal (deg)')
    ax.set_title('Drift as a magnitude, not a share\n(robust estimator)', pad=3, fontsize=7.5)
    ax.legend(frameon=False, fontsize=6.5)
    fig.suptitle('Variance decomposition: how much of the across-trial spread is slow drift '
                 'rather than trial-to-trial noise', fontsize=8)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    ascdir = sys.argv[1]
    outdir = sys.argv[2] if len(sys.argv) > 2 else '.'
    os.makedirs(outdir, exist_ok=True)
    D = {}
    for s in sorted(CAL):
        p = os.path.join(ascdir, f'MN{s}.asc')
        if not os.path.exists(p):
            print(f'sbj_{s}: {p} not found'); continue
        tr = parse(p)
        D[s] = {}
        for key in ('fix', 'iti'):
            idx, bx, by, blk, dpp = to_deg(tr, s, key[0] if key == 'fix' else 'i')
            D[s][key] = (idx, bx, by, blk, dpp)
            D[s][key + '_dec'] = (decompose(idx, bx, blk), decompose(idx, by, blk))
            D[s][key + '_rob'] = (decompose(idx, bx, blk, True),
                                  decompose(idx, by, blk, True))
        print(f"sbj_{s}: {len(D[s]['fix'][0])} fixation-window trials, "
              f"{len(D[s]['iti'][0])} ITI trials, {D[s]['fix'][4]:.5f} deg/pixel")

    print(f"\n{'='*94}\nHER METRIC ON OUR DATA   (SD in degrees; share = fraction of "
          f"across-trial variance that is drift)")
    for key, name in (('fix', 'PRE-ENCODING FIXATION  [-200 0] ms, fixation point on screen'),
                      ('iti', 'INTER-TRIAL INTERVAL   free viewing, upper bound')):
        print(f"\n{name}")
        print(f"  {'':8s} {'axis':5s} {'median':>7s} | {'SD':>6s} {'local':>6s} "
              f"{'share':>6s} {'drift':>6s} |{'  robust:':>10s} {'SD':>6s} {'local':>6s} "
              f"{'share':>6s} {'drift':>6s}")
        for s in D:
            idx, bx, by, blk, _ = D[s][key]
            for ax_i, (axn, v) in enumerate((('x', bx), ('y', by))):
                t1, l1, s1, d1, _ = D[s][key + '_dec'][ax_i]
                t2, l2, s2, d2, _ = D[s][key + '_rob'][ax_i]
                print(f"  sbj_{s}   {axn:5s} {np.median(v):+7.2f} | {t1:6.2f} {l1:6.2f} "
                      f"{s1:6.2f} {d1:6.2f} |{'':10s} {t2:6.2f} {l2:6.2f} {s2:6.2f} {d2:6.2f}")
    print('\nfigures:')
    fig_overtrials(D, os.path.join(outdir, 'd06_fixation_over_trials.png'))
    fig_share(D, os.path.join(outdir, 'd07_drift_share.png'))


if __name__ == '__main__':
    main()
