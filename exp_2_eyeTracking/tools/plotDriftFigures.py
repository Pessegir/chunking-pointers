#!/usr/bin/env python3
"""Figures for the gaze-drift audit: is the apparent screen centre stable?

Read-only. Takes a directory of edf2asc conversions of the MAIN-PHASE EDFs and
writes five figures plus one CSV per participant.

    edf2asc -y -t -res -miss NaN -q -p <out> data_r0013/sbj_61/MN61.edf
    python3 -I tools/plotDriftFigures.py <ascdir> [outdir]

The measurement, in one paragraph: during the ITI the fixation circle and the
hexagon frame are on screen, so the median gaze over BASELINE_WINDOW_START ->
TRIAL_END estimates that trial's offset between reported and true gaze. It is an
UPPER bound - v6x is free viewing and ITI fixation is not enforced, so genuine
looking-away inflates it. Drift, if it exists, is that offset growing with
position in the block; a per-block recalibration should reset it each time.

Companion to tools/auditGeometryDrift.py (same parser, same numbers) and
docs/SETUP_GEOMETRY_AND_DRIFT_AUDIT_v2.md.
"""
import sys, os, math, csv
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.colors import LinearSegmentedColormap, Normalize
from scipy import stats

# --- what the rig was ----------------------------------------------------
# pxPerDeg measured with calibrateScreen on the rig each participant ran on,
# read out of sbj_<id>_r0013MainSIandP.mat (p.screenCal). NOT the tracker's own
# value: EEGBETADELLPC1 (sbj_62) reports 59.15 px/deg against 40.32 measured.
CAL = {
    '51': dict(pxdeg=32.658, dist=57, host='ssbfg060gamaPc1', hostpxdeg=32.88),
    '61': dict(pxdeg=32.775, dist=57, host='ssbfg060gamaPc1', hostpxdeg=32.86),
    '62': dict(pxdeg=40.323, dist=64, host='EEGBETADELLPC1',  hostpxdeg=59.15),
}
CENTRE = (960.0, 540.0)
AOI_DEG = 1.5                      # planned AOI radius
MIN_BASELINE_SAMPLES = 50          # 100 ms at 500 Hz
TRIALS_PER_BLOCK = 42

# --- house style (matches analysis/pipeline/group_figs.m) ----------------
INK, INK2, INK3 = '#1f1f1d', '#52514e', '#8a8984'
GRID, BAND = '#d9d8d3', '#f1f0ec'
SUBJ_COL = {'51': '#4a3aa7', '61': '#008300', '62': '#e34948'}
SUBJ_MK = {'51': 's', '61': 'o', '62': '^'}
# Single-hue sequential ramp for "position within the block", from group_figs.
SEQ = LinearSegmentedColormap.from_list('r0013seq', [
    '#cde2fb', '#9ec5f4', '#6da7ec', '#3987e5', '#2a78d6', '#1c5cab', '#0d366b'])
plt.rcParams.update({
    'font.family': 'DejaVu Sans', 'font.size': 7.5,
    'axes.linewidth': 0.6, 'axes.edgecolor': INK2,
    'axes.labelcolor': INK, 'axes.titlesize': 8.5, 'axes.titlecolor': INK,
    'xtick.color': INK2, 'ytick.color': INK2,
    'xtick.direction': 'out', 'ytick.direction': 'out',
    'figure.facecolor': 'white', 'axes.facecolor': 'white', 'savefig.dpi': 200,
})


def tidy(ax):
    ax.spines['top'].set_visible(False)
    ax.spines['right'].set_visible(False)
    ax.tick_params(length=2.5, width=0.6)


# =========================================================================
def parse(path):
    """Stream one ASC -> per-trial ITI baselines, and the drift-check times."""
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
                xs = [v for v in (xl, xr) if math.isfinite(v)]
                ys = [v for v in (yl, yr) if math.isfinite(v)]
                ps = [v for v in (pl, pr) if math.isfinite(v) and v > 0]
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
                        block=block, t=(tbase - t0) / 1000.0, n=len(buf),
                        dx=float(np.median([b[0] for b in buf])) - CENTRE[0],
                        dy=float(np.median([b[1] for b in buf])) - CENTRE[1],
                        pupil=float(np.median(pup)) if pup else float('nan')))
                inbase = False
            elif key == 'DRIFTCORRECT' and 'LEFT' in line:
                drifts.append((t - t0) / 1000.0)
    return trials, drifts


def load(ascdir, subj):
    """Per-trial table for one participant, in degrees, with within-block index."""
    trials, drifts = parse(os.path.join(ascdir, f'MN{subj}.asc'))
    trials = [t for t in trials if t['block'] is not None]
    trials.sort(key=lambda t: t['t'])
    k = CAL[subj]['pxdeg']
    seen = {}
    for tr in trials:
        seen[tr['block']] = seen.get(tr['block'], 0) + 1
        tr['inblock'] = seen[tr['block']]            # 1..42
        tr['dxd'], tr['dyd'] = tr['dx'] / k, tr['dy'] / k
        tr['r'] = math.hypot(tr['dxd'], tr['dyd'])
    return trials, drifts


def tocols(trials):
    g = lambda f: np.array([t[f] for t in trials], float)
    return dict(dx=g('dxd'), dy=g('dyd'), r=g('r'), block=g('block'),
                inblock=g('inblock'), t=g('t') / 60.0, pupil=g('pupil'))


def write_csv(trials, subj, outdir):
    f = os.path.join(outdir, f'driftTrials_sbj{subj}.csv')
    with open(f, 'w', newline='') as fh:
        w = csv.writer(fh)
        w.writerow(['block', 'trial_in_block', 'minutes_into_session',
                    'dx_deg', 'dy_deg', 'radial_deg', 'pupil_area_au',
                    'n_baseline_samples'])
        for t in trials:
            w.writerow([t['block'], t['inblock'], f"{t['t']/60:.3f}",
                        f"{t['dxd']:.4f}", f"{t['dyd']:.4f}", f"{t['r']:.4f}",
                        f"{t['pupil']:.1f}", t['n']])
    return f


# =========================================================================
def fig_distribution(D, outfile):
    """d01 - the zero-centred offset distributions, first vs last third of block."""
    subs = list(D)
    fig, axes = plt.subplots(2, len(subs), figsize=(7.1, 3.9), sharex=True,
                             constrained_layout=True)
    bins = np.linspace(-4, 4, 65)
    for j, s in enumerate(subs):
        c = tocols(D[s]['tr'])
        early = c['inblock'] <= TRIALS_PER_BLOCK / 3
        late = c['inblock'] > 2 * TRIALS_PER_BLOCK / 3
        for i, (lab, v) in enumerate((('horizontal', c['dx']), ('vertical', c['dy']))):
            ax = axes[i, j]
            ax.axvspan(-AOI_DEG, AOI_DEG, color=BAND, zorder=0)
            ax.axvline(0, color=INK3, lw=0.8, ls=(0, (3, 2)), zorder=1)
            ax.hist(v[early], bins=bins, color=SUBJ_COL[s], alpha=0.30,
                    label='first 14 trials of block', zorder=2)
            ax.hist(v[late], bins=bins, histtype='step', lw=1.4,
                    color=SUBJ_COL[s], label='last 14 trials of block', zorder=3)
            me, ml = np.median(v[early]), np.median(v[late])
            tidy(ax)
            ax.set_xlim(-4, 4)
            ax.set_ylim(0, ax.get_ylim()[1] * 1.30)      # headroom for the label
            ax.annotate(f'median {me:+.2f}° → {ml:+.2f}°',
                        xy=(0.03, 0.97), xycoords='axes fraction', ha='left',
                        va='top', fontsize=6.6, color=INK2)
            if j == 0:
                ax.set_ylabel(f'{lab} offset\n(number of trials)')
            if i == 1:
                ax.set_xlabel('offset from screen centre (deg)')
            if i == 0:
                ax.set_title(f"sbj_{s}   {CAL[s]['pxdeg']:.1f} px/deg", pad=3)
    h = [plt.Rectangle((0, 0), 1, 1, fc=INK3, alpha=0.30),
         Line2D([0], [0], color=INK2, lw=1.4)]
    fig.legend(h, ['first third of each block', 'last third of each block'],
               loc='outside lower center', ncol=2, frameon=False, fontsize=7)
    fig.suptitle('Where the eye sat during the ITI, when the fixation circle was on screen\n'
                 'Shaded band = the 1.5° AOI radius. Drift would move the outlined '
                 'histogram away from zero.', fontsize=8, color=INK)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def fig_map(D, outfile):
    """d02 - 2D offset map, coloured by position within the block."""
    subs = list(D)
    fig, axes = plt.subplots(1, len(subs), figsize=(7.1, 2.9),
                             constrained_layout=True)
    norm = Normalize(1, TRIALS_PER_BLOCK)
    for j, s in enumerate(subs):
        ax, c = axes[j], tocols(D[s]['tr'])
        ax.add_patch(plt.Circle((0, 0), AOI_DEG, fill=False, ec=INK3, lw=0.9,
                                ls=(0, (4, 3)), zorder=4))
        ax.axhline(0, color=GRID, lw=0.7, zorder=1)
        ax.axvline(0, color=GRID, lw=0.7, zorder=1)
        ax.scatter(c['dx'], c['dy'], c=c['inblock'], cmap=SEQ, norm=norm,
                   s=9, lw=0.25, ec='white', zorder=3)
        mx, my = c['dx'].mean(), c['dy'].mean()
        ax.annotate('', xy=(mx, my), xytext=(0, 0), zorder=5,
                    arrowprops=dict(arrowstyle='-|>', color=INK, lw=1.3,
                                    shrinkA=0, shrinkB=0))
        ax.annotate(f'mean [{mx:+.2f} {my:+.2f}]°', xy=(0.5, 0.02),
                    xycoords='axes fraction', ha='center', fontsize=6.6, color=INK)
        ax.set_aspect('equal')
        ax.set_xlim(-4, 4); ax.set_ylim(-4, 4)
        ax.invert_yaxis()                      # screen coords: +y is down
        tidy(ax)
        ax.set_title(f'sbj_{s}', pad=3, color=SUBJ_COL[s])
        ax.set_xlabel('horizontal offset (deg)')
        if j == 0:
            ax.set_ylabel('vertical offset (deg)\n+ = below centre')
    cb = fig.colorbar(plt.cm.ScalarMappable(norm=norm, cmap=SEQ), ax=axes,
                      fraction=0.025, pad=0.015)
    cb.set_label('trial position within the block', fontsize=7)
    cb.outline.set_visible(False)
    cb.ax.tick_params(length=2, width=0.6, labelsize=6.5)
    fig.suptitle('Per-trial ITI gaze offset. Within-block drift would show as the dark '
                 'points sitting further out than the light ones.', fontsize=8, color=INK)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def fig_withinblock(D, outfile):
    """d03 - the direct test: offset against position within the block.

    Binned into 7 bins of 6 trials and summarised with the MEDIAN: a single
    trial where the participant looked away during the ITI puts a 10 deg
    value into a 6-block mean and swamps the effect being looked for.
    """
    subs = list(D)
    nb, w = 7, TRIALS_PER_BLOCK // 7                  # 7 bins of 6 trials
    ctr = np.arange(nb) * w + (w + 1) / 2
    fig, axes = plt.subplots(1, len(subs) + 1, figsize=(7.4, 2.6),
                             constrained_layout=True)
    pooled = []
    for j, s in enumerate(subs):
        ax, c = axes[j], tocols(D[s]['tr'])
        ib = np.minimum(((c['inblock'] - 1) // w).astype(int), nb - 1)
        med = np.array([np.median(c['r'][ib == i]) for i in range(nb)])
        lo = np.array([np.percentile(c['r'][ib == i], 25) for i in range(nb)])
        hi = np.array([np.percentile(c['r'][ib == i], 75) for i in range(nb)])
        ax.fill_between(ctr, lo, hi, color=SUBJ_COL[s], alpha=0.18, lw=0)
        ax.plot(ctr, med, color=SUBJ_COL[s], lw=1.3, marker=SUBJ_MK[s], ms=3.6,
                mew=0, zorder=3)
        # Theil-Sen, not least squares: the panel plots medians, and one
        # look-away trial at 10 deg drags an OLS line clean off the data.
        sl, ic, _, _ = stats.theilslopes(c['r'], c['inblock'])
        pv = stats.kendalltau(c['inblock'], c['r']).pvalue
        xs = np.array([1, TRIALS_PER_BLOCK])
        ax.plot(xs, ic + sl * xs, color=INK, lw=1.1, ls=(0, (4, 2)), zorder=4)
        ax.annotate(f'{sl*TRIALS_PER_BLOCK:+.2f}° across a block\np = {pv:.2f}',
                    xy=(0.04, 0.96), xycoords='axes fraction', va='top',
                    fontsize=6.8, color=INK2)
        tidy(ax)
        ax.set_ylim(0, 1.7)
        ax.set_xlim(0, TRIALS_PER_BLOCK + 1)
        ax.set_title(f'sbj_{s}', pad=3, color=SUBJ_COL[s])
        ax.set_xlabel('trial within block')
        if j == 0:
            ax.set_ylabel('radial offset (deg)\nmedian, IQR band')
        pooled.append((c['inblock'], c['r'] - np.median(c['r'])))

    ax = axes[-1]
    xi = np.concatenate([p[0] for p in pooled])
    yi = np.concatenate([p[1] for p in pooled])
    ib = np.minimum(((xi - 1) // w).astype(int), nb - 1)
    med = np.array([np.median(yi[ib == i]) for i in range(nb)])
    lo = np.array([np.percentile(yi[ib == i], 25) for i in range(nb)])
    hi = np.array([np.percentile(yi[ib == i], 75) for i in range(nb)])
    ax.axhline(0, color=GRID, lw=0.7)
    ax.fill_between(ctr, lo, hi, color=INK3, alpha=0.25, lw=0)
    ax.plot(ctr, med, color=INK, lw=1.3, marker='D', ms=3.2, mew=0, zorder=3)
    sl, ic, _, _ = stats.theilslopes(yi, xi)
    pv = stats.kendalltau(xi, yi).pvalue
    xs = np.array([1, TRIALS_PER_BLOCK])
    ax.plot(xs, ic + sl * xs, color=INK, lw=1.1, ls=(0, (4, 2)))
    ax.annotate(f'all three, each centred on\nits own median: '
                f'{sl*TRIALS_PER_BLOCK:+.2f}° across\na block, p = {pv:.2f}',
                xy=(0.04, 0.96), xycoords='axes fraction', va='top',
                fontsize=6.8, color=INK2)
    tidy(ax)
    ax.set_ylim(-0.5, 0.5)
    ax.set_xlim(0, TRIALS_PER_BLOCK + 1)
    ax.set_title('pooled', pad=3)
    ax.set_xlabel('trial within block')
    ax.set_ylabel('offset relative to each\nparticipant\u2019s median (deg)')
    fig.suptitle('Does the offset grow as a block runs on? A full nine-point '
                 'recalibration happens at every block boundary.', fontsize=8, color=INK)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def fig_timeline(D, outfile):
    """d04 - the whole session, with the block boundaries marked."""
    subs = list(D)
    fig, axes = plt.subplots(len(subs), 1, figsize=(7.1, 4.4),
                             constrained_layout=True, sharex=True)
    for j, s in enumerate(subs):
        ax, c = axes[j], tocols(D[s]['tr'])
        for b in np.unique(c['block']):
            sel = c['block'] == b
            ax.axvline(c['t'][sel].min(), color=GRID, lw=0.8, zorder=1)
            ax.plot([c['t'][sel].min(), c['t'][sel].max()],
                    [np.median(c['r'][sel])] * 2, color=INK, lw=1.6, zorder=4)
        ax.scatter(c['t'], c['r'], s=6, color=SUBJ_COL[s], alpha=0.45, lw=0, zorder=2)
        for d in D[s]['drifts']:
            ax.axvline(d / 60.0, color='#eb6834', lw=1.0, ls=(0, (2, 2)), zorder=3)
        ax.axhline(AOI_DEG, color=INK3, lw=0.8, ls=(0, (3, 2)), zorder=1)
        tidy(ax)
        ax.set_ylim(0, 4)
        clipped = int((c['r'] > 4).sum())
        if clipped:
            ax.annotate(f'{clipped} of {len(c["r"])} trials above 4°, not shown',
                        xy=(0.995, 0.93), xycoords='axes fraction', ha='right',
                        va='top', fontsize=6.3, color=INK3)
        ax.set_ylabel(f'sbj_{s}\nradial offset (deg)', color=SUBJ_COL[s])
        if j == len(subs) - 1:
            ax.set_xlabel('minutes into the main phase')
    h = [Line2D([0], [0], color=INK, lw=1.6),
         Line2D([0], [0], color=GRID, lw=0.8),
         Line2D([0], [0], color='#eb6834', lw=1.0, ls=(0, (2, 2))),
         Line2D([0], [0], color=INK3, lw=0.8, ls=(0, (3, 2)))]
    fig.legend(h, ['per-block median', 'block boundary (full recalibration)',
                   'drift check', '1.5° AOI radius'],
               loc='outside lower center', ncol=4, frameon=False, fontsize=7)
    fig.suptitle('Each block starts from a fresh nine-point calibration. '
                 'A session-long drift would make the heavy medians climb.',
                 fontsize=8, color=INK)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


def fig_pupil(D, outfile):
    """d05 - the camera-distance question: is the pupil scale stable WITHIN a session?

    A camera that was moved mid-session would put a STEP in the baseline pupil at
    one block boundary of one participant. What is actually there is a sawtooth -
    a decline through each block, recovered over the break - which is the same in
    all three and is the participant, not the hardware.
    """
    subs = list(D)
    nb, w = 7, TRIALS_PER_BLOCK // 7
    ctr = np.arange(nb) * w + (w + 1) / 2
    fig, axes = plt.subplots(1, 3, figsize=(7.4, 2.7), constrained_layout=True)

    ax = axes[0]
    for j, s in enumerate(subs):
        v = tocols(D[s]['tr'])['pupil']
        v = v[np.isfinite(v)]
        p = ax.violinplot(v, positions=[j], widths=0.7, showextrema=False)
        for b in p['bodies']:
            b.set_facecolor(SUBJ_COL[s]); b.set_alpha(0.35); b.set_linewidth(0)
        ax.plot([j], [np.median(v)], marker=SUBJ_MK[s], ms=4.5,
                color=SUBJ_COL[s], mew=0)
        ax.annotate(f'{np.median(v):.0f}', xy=(j, np.median(v)), xytext=(8, 0),
                    textcoords='offset points', fontsize=6.8, color=INK2, va='center')
    ax.set_xticks(range(len(subs)))
    ax.set_xticklabels([f'sbj_{s}' for s in subs])
    tidy(ax)
    ax.set_ylabel('ITI pupil area (arbitrary units)')
    ax.set_title('Between participants: the scale\ndiffers by a factor of 1.20',
                 pad=3, fontsize=7.5)

    ax = axes[1]
    for s in subs:
        c = tocols(D[s]['tr'])
        k = np.arange(len(c['pupil'])) // 6
        xs = np.array([np.mean(np.arange(len(c['pupil']))[k == i]) + 1
                       for i in np.unique(k)])
        ys = np.array([100 * (np.nanmedian(c['pupil'][k == i])
                              / np.nanmedian(c['pupil']) - 1) for i in np.unique(k)])
        ax.plot(xs, ys, color=SUBJ_COL[s], lw=1.0, label=f'sbj_{s}')
        for b in np.unique(c['block'])[1:]:
            ax.axvline(np.argmax(c['block'] == b) + 1, color=GRID, lw=0.7, zorder=0)
    ax.axhline(0, color=INK3, lw=0.6, ls=(0, (3, 2)))
    tidy(ax)
    ax.set_xlabel('trial through the session')
    ax.set_ylabel('% of that participant\u2019s session median')
    ax.set_title('Within a session: recoveries at\nthe breaks, no offset step',
                 pad=3, fontsize=7.5)
    ax.legend(frameon=False, fontsize=6.6, loc='lower right', ncol=3,
              columnspacing=0.8, handlelength=1.2)

    ax = axes[2]
    for s in subs:
        c = tocols(D[s]['tr'])
        ib = np.minimum(((c['inblock'] - 1) // w).astype(int), nb - 1)
        ys = np.array([100 * (np.nanmedian(c['pupil'][ib == i])
                              / np.nanmedian(c['pupil']) - 1) for i in range(nb)])
        ax.plot(ctr, ys, color=SUBJ_COL[s], lw=1.3, marker=SUBJ_MK[s], ms=3.5,
                mew=0, label=f'sbj_{s}')
    ax.axhline(0, color=INK3, lw=0.6, ls=(0, (3, 2)))
    tidy(ax)
    ax.set_xlabel('trial within block')
    ax.set_ylabel('% of that participant\u2019s session median')
    ax.set_title('Mostly declining through a block:\nblock position is a nuisance term',
                 pad=3, fontsize=7.5)
    fig.suptitle('Camera-to-eye distance was set once per participant, so it is a constant '
                 'gain within a session — which a within-subject contrast removes.',
                 fontsize=8, color=INK)
    fig.savefig(outfile, bbox_inches='tight')
    plt.close(fig)
    print('   ', outfile)


# =========================================================================
def stats_report(D):
    print('\n' + '=' * 78)
    print('PER-PARTICIPANT SUMMARY (ITI baseline offset, degrees)')
    allg = []
    for s, d in D.items():
        c = tocols(d['tr'])
        mv = math.hypot(c['dx'].mean(), c['dy'].mean())
        print(f"\nsbj_{s}  n = {len(c['r'])} trials  ({CAL[s]['pxdeg']:.2f} px/deg, "
              f"{CAL[s]['dist']} cm entered, host {CAL[s]['hostpxdeg']:.2f} px/deg)")
        print(f"  median radial {np.median(c['r']):.2f}  | bias vector "
              f"[{c['dx'].mean():+.2f} {c['dy'].mean():+.2f}] = {mv:.2f}  "
              f"| systematic ratio {mv/c['r'].mean():.2f}")
        lr = stats.linregress(c['inblock'], c['r'])
        print(f"  within-block  {lr.slope*TRIALS_PER_BLOCK:+.3f} deg/block  "
              f"(r = {lr.rvalue:+.3f}, p = {lr.pvalue:.3f})")
        lt = stats.linregress(c['t'], c['r'])
        print(f"  whole session {lt.slope:+.4f} deg/min  (p = {lt.pvalue:.3f})")
        g = []
        for b in np.unique(c['block']):
            sel = c['block'] == b
            third = max(1, int(sel.sum() // 3))
            rr = c['r'][sel][np.argsort(c['t'][sel])]
            g.append(np.median(rr[-third:]) - np.median(rr[:third]))
        tt = stats.ttest_1samp(g, 0)
        print(f"  last third - first third {np.mean(g):+.3f} deg "
              f"(t({len(g)-1}) = {tt.statistic:+.2f}, p = {tt.pvalue:.3f}, "
              f"{sum(x > 0 for x in g)}/{len(g)} blocks grew)")
        pu = c['pupil'][np.isfinite(c['pupil'])]
        print(f"  ITI pupil area median {np.median(pu):.0f} a.u., "
              f"between-block spread {100*np.std([np.nanmedian(c['pupil'][c['block']==b]) for b in np.unique(c['block'])])/np.median(pu):.1f}% of it")
        allg += g
    tt = stats.ttest_1samp(allg, 0)
    print(f"\nPOOLED over {len(allg)} blocks: {np.mean(allg):+.3f} deg from the first "
          f"third of a block to the last (t({len(allg)-1}) = {tt.statistic:+.2f}, "
          f"p = {tt.pvalue:.3f})")
    pm = [np.nanmedian([t['pupil'] for t in D[s]['tr']]) for s in D]
    print(f"Between-participant pupil scale: {min(pm):.0f} to {max(pm):.0f} a.u., "
          f"a factor of {max(pm)/min(pm):.2f}")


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
            print(f'sbj_{s}: {p} not found - convert it first')
            continue
        tr, dr = load(ascdir, s)
        D[s] = dict(tr=tr, drifts=dr)
        print(f'sbj_{s}: {len(tr)} trials, drift checks at '
              f"{', '.join(f'{d:.0f}s' for d in dr) or 'none'}  -> "
              f'{write_csv(tr, s, outdir)}')
    if not D:
        sys.exit('nothing to plot')
    print('\nfigures:')
    fig_distribution(D, os.path.join(outdir, 'd01_offset_distribution.png'))
    fig_map(D, os.path.join(outdir, 'd02_drift_map.png'))
    fig_withinblock(D, os.path.join(outdir, 'd03_within_block.png'))
    fig_timeline(D, os.path.join(outdir, 'd04_session_timeline.png'))
    fig_pupil(D, os.path.join(outdir, 'd05_pupil_scale.png'))
    stats_report(D)


if __name__ == '__main__':
    main()
