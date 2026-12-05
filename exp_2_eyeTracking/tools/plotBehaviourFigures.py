#!/usr/bin/env python3
"""Behavioural figures for r0013. Read-only apart from the figures it writes.

    python3 -I tools/plotBehaviourFigures.py

Writes PDF (for slides) and PNG to analysis/figs/behaviour_N5/:

  fig1_two_cue_conditions   the four two-cue cells in the order C-C, N-C, N-N, C-N
  fig2_load                 error and access at load 3 vs load 6, chunk vs independent
  fig3_CI_vs_II             the C-I vs I-I comparison, per participant

Naming follows the spoken shorthand: the pair is "first cue - probed item", C for
a learned chunk member and I for an independent (non-chunk) colour, so C-I is the
chunk cued first and an independent colour probed. In the design matrix those are
A3 = C-C, A6 = I-C, A4 = I-I, A5 = C-I.

Colour carries ONE thing throughout: what was probed. Blue = the probed colour
belonged to a learned chunk, orange = it did not. The first cue's identity is
carried by position and by the x labels, never by a third hue.

House palette; the pair was checked for colour-vision separation before use
(OKLab dE x100: 33.6 normal, 24.5 protanopia, 31.6 deuteranopia, 43.8
tritanopia, against a floor of 15 normal / target 8 CVD), so no secondary
encoding is required - position still distinguishes every mark anyway.
"""
import os
import sys
import statistics as st

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import behaviourByCondition as B                                    # noqa: E402

# ---------------------------------------------------------------- house palette
CHUNK = "#2a78d6"          # probed colour was part of a learned chunk
INDEP = "#eb6834"          # probed colour was an independent (non-chunk) item
INK = "#1a1a1a"            # primary text
INK2 = "#4d4d4d"           # secondary text
MUTED = "#8a8a8a"          # per-participant marks, reference lines
GRID = "#e2e2e2"
SURFACE = "#ffffff"

plt.rcParams.update({
    "figure.facecolor": SURFACE, "axes.facecolor": SURFACE,
    "savefig.facecolor": SURFACE,
    "font.family": "DejaVu Sans", "font.size": 10,
    "axes.edgecolor": "#c9c9c9", "axes.linewidth": 0.8,
    "axes.labelcolor": INK, "text.color": INK,
    "xtick.color": INK2, "ytick.color": INK2,
    "xtick.labelsize": 10, "ytick.labelsize": 9,
    "axes.titlesize": 11, "axes.titleweight": "bold", "axes.titlecolor": INK,
    "legend.frameon": False, "legend.fontsize": 9,
    "lines.linewidth": 2.0, "lines.markersize": 8,
    "pdf.fonttype": 42, "ps.fonttype": 42,
})


def mean_sem(vals):
    """Mean across participants, and its standard error. The group summary is a
    MEAN because N is 4-5 - a median of five numbers is one participant's value."""
    m = st.mean(vals)
    sem = (st.stdev(vals) / len(vals) ** 0.5) if len(vals) > 1 else 0.0
    return m, sem


SAMPLE_NOTE = ""      # e.g. "N = 4 (sbj_63 excluded)." - set in main(), stamped on
                      # every figure so a reduced sample can never reach a slide unlabelled


def recessive(ax, ygrid=True):
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    if ygrid:
        ax.yaxis.grid(True, color=GRID, linewidth=0.8)
        ax.set_axisbelow(True)
    ax.tick_params(length=3, width=0.8)


def rounded_bar(ax, x, height, width, color, radius_pts=4):
    """Thin bar anchored to the baseline with rounded data-end."""
    r = radius_pts / 72.0
    ax.add_patch(FancyBboxPatch(
        (x - width / 2, 0), width, max(height - 1e-9, 1e-9),
        boxstyle="round,pad=0,rounding_size=%f" % min(r, width / 2),
        linewidth=0, facecolor=color, mutation_aspect=1, clip_on=False, zorder=2))


def load_data(excluded=()):
    exp, data, res = B.paths()
    subs = []
    import glob
    import re
    for p in sorted(glob.glob(os.path.join(data, "sbj_*"))):
        name = os.path.basename(p)
        m = re.fullmatch(r"sbj_(\d+)", name)
        if m and os.path.isdir(p) and m.group(1) not in excluded:
            rows = B.load(p, m.group(1))
            if rows:
                subs.append((m.group(1), rows))
    return exp, subs


# ------------------------------------------------------------------- figure 1
COND = [("C-C", {"A3"}, CHUNK), ("I-C", {"A6"}, CHUNK),
        ("I-I", {"A4"}, INDEP), ("C-I", {"A5"}, INDEP)]
XPOS = [0.0, 1.0, 2.4, 3.4]        # gap separates "chunk probed" from "independent probed"


def fig1(subs, outdir, error_only=False):
    """error_only draws the left panel alone, laid out for a slide rather than
    cropped out of the two-panel version - the title and caption span both."""
    if error_only:
        fig, ax0 = plt.subplots(1, 1, figsize=(7.0, 4.6))
        axes = [ax0]
    else:
        fig, axes = plt.subplots(1, 2, figsize=(9.6, 4.3))

    # --- panel A: median absolute error
    ax = axes[0]
    for (lab, cells, col), x in zip(COND, XPOS):
        vals = [B.med(r, cells) for _, r in subs]
        m, sem = mean_sem(vals)
        rounded_bar(ax, x, m, 0.62, col)
        ax.errorbar(x, m, yerr=sem, fmt="none", ecolor=INK2, elinewidth=1.4,
                    capsize=5, capthick=1.4, zorder=5)
        ax.plot(np.full(len(vals), x) + np.linspace(-.16, .16, len(vals)), vals,
                "o", color=MUTED, markersize=5, markeredgecolor=SURFACE,
                markeredgewidth=1.4, zorder=3,
                label="individual participants" if x == 0 else None)
    ax.set_xticks(XPOS)
    ax.set_xticklabels([c[0] for c in COND], fontweight="bold")
    ax.set_ylabel("median absolute error (degrees)")
    # With one panel the suptitle already says what this is; a panel title here
    # just pushes the axes down and repeats the y label.
    if not error_only:
        ax.set_title("Precision of the probed colour", loc="left")
    ax.set_xlim(-0.6, 4.0)
    recessive(ax)
    ax.legend(loc="upper left", handletextpad=0.4)

    # --- panel B: access rate
    if not error_only:
        ax = axes[1]
        for (lab, cells, col), x in zip(COND, XPOS):
            vals = [B.access(r, cells) for _, r in subs]
            ax.plot(np.full(len(vals), x) + np.linspace(-.16, .16, len(vals)), vals,
                    "o", color=MUTED, markersize=5, markeredgecolor=SURFACE,
                    markeredgewidth=1.4, zorder=3)
            m, sem = mean_sem(vals)
            ax.plot([x - .31, x + .31], [m] * 2, color=col, lw=3.2,
                    solid_capstyle="round", zorder=4)
            ax.errorbar(x, m, yerr=sem, fmt="none", ecolor=INK2, elinewidth=1.4,
                        capsize=5, capthick=1.4, zorder=5)
        ax.axhline(33.3, color=MUTED, lw=1.2, ls=(0, (4, 3)), zorder=1)
        ax.text(3.95, 34.5, "chance", color=INK2, fontsize=8.5, ha="right", va="bottom")
        ax.set_xticks(XPOS)
        ax.set_xticklabels([c[0] for c in COND], fontweight="bold")
        ax.set_ylabel("colour retrieved at all (%)")
        ax.set_title("How often the colour was available", loc="left")
        ax.set_xlim(-0.6, 4.0)
        ax.set_ylim(30, 103)
        recessive(ax)

    for ax in axes:
        ax.annotate("probed colour\nfrom a CHUNK", xy=(0.5, -0.145),
                    xycoords=("data", "axes fraction"), ha="center", va="top",
                    fontsize=9, color=CHUNK, fontweight="bold")
        ax.annotate("probed colour\nINDEPENDENT", xy=(2.9, -0.145),
                    xycoords=("data", "axes fraction"), ha="center", va="top",
                    fontsize=9, color=INDEP, fontweight="bold")

    if error_only:
        fig.suptitle("Two-cue trials: first cue → probed colour\n"
                     "(C = chunk member, I = independent)",
                     fontsize=11.5, fontweight="bold", color=INK, x=0.012, ha="left")
        fig.text(0.012, 0.015,
                 "Six-colour displays only, so set size is identical and within-set\n"
                 "and across-set trials are equally frequent. 30 trials per condition\n"
                 "per participant. " + SAMPLE_NOTE,
                 fontsize=8.5, color=INK2, ha="left")
        fig.tight_layout(rect=(0, 0.10, 1, 0.90))
        save(fig, outdir, "fig1_two_cue_conditions_ERROR_ONLY")
        return
    fig.suptitle("Two-cue trials: first cue → probed colour     "
                 "(C = chunk member, I = independent)",
                 fontsize=11.5, fontweight="bold", color=INK, x=0.012, ha="left")
    fig.text(0.012, 0.015,
             "Six-colour displays only, so set size is identical and within-set "
             "and across-set trials are equally frequent. 30 trials per condition "
             "per participant. " + SAMPLE_NOTE,
             fontsize=8.5, color=INK2, ha="left")
    fig.tight_layout(rect=(0, 0.075, 1, 0.93))
    save(fig, outdir, "fig1_two_cue_conditions")


# ------------------------------------------------------------------- figure 2
def fig2(subs, outdir, series, stem, suptitle, note, xlabels, error_only=False):
    """Load 3 vs load 6 with the cue structure held constant, so the only thing
    that changes along x is how many colours were on screen. error_only draws the
    left panel alone, laid out for a slide rather than cropped."""
    SERIES = series
    if error_only:
        fig, ax0 = plt.subplots(1, 1, figsize=(7.0, 4.6))
        axes = [ax0]
        stem = stem + "_ERROR_ONLY"
    else:
        fig, axes = plt.subplots(1, 2, figsize=(9.6, 4.3))
    x = [0, 1]

    for ax, (metric, fn, ylab, title) in zip(axes, [
            ("error", B.med, "median absolute error (degrees)",
             "Precision of the probed colour"),
            ("access", B.access, "colour retrieved at all (%)",
             "How often the colour was available")]):
        for name, col, c3, c6, mk in SERIES:
            per = [[fn(r, c3), fn(r, c6)] for _, r in subs]
            for p in per:
                ax.plot(x, p, color=col, lw=1.0, alpha=0.30, zorder=2)
            m0, s0 = mean_sem([p[0] for p in per])
            m1, s1 = mean_sem([p[1] for p in per])
            g = [m0, m1]
            ax.errorbar(x, g, yerr=[s0, s1], color=col, lw=2.6, marker=mk,
                        markersize=9, markeredgecolor=SURFACE, markeredgewidth=1.6,
                        ecolor=col, elinewidth=1.6, capsize=5, capthick=1.6,
                        zorder=4, label=name, solid_capstyle="round")
            d = g[1] - g[0]
            ax.annotate("%+.1f%s" % (d, "°" if metric == "error" else " pts"),
                        xy=(1.04, g[1]), xycoords="data", color=col,
                        fontsize=10, fontweight="bold", va="center", ha="left")
        ax.set_xticks(x)
        ax.set_xticklabels(xlabels)
        ax.set_xlim(-0.22, 1.42)
        ax.set_ylabel(ylab)
        if not error_only:
            ax.set_title(title, loc="left")
        recessive(ax)
    if not error_only:
        axes[1].axhline(33.3, color=MUTED, lw=1.2, ls=(0, (4, 3)), zorder=1)
    axes[0].legend(loc="upper left", handletextpad=0.5)

    fig.suptitle(suptitle, fontsize=11.5, fontweight="bold", color=INK,
                 x=0.012, ha="left")
    cap = note + " " + SAMPLE_NOTE
    if error_only:
        words, lines, cur = cap.split(), [], ""
        for w in words:
            if len(cur) + len(w) + 1 > 68:
                lines.append(cur); cur = w
            else:
                cur = (cur + " " + w).strip()
        lines.append(cur)
        cap = "\n".join(lines)
    fig.text(0.012, 0.015, cap, fontsize=8.5, color=INK2, ha="left")
    fig.tight_layout(rect=(0, 0.11 if error_only else 0.075, 1,
                           0.91 if error_only else 0.93))
    save(fig, outdir, stem)


# ------------------------------------------------------------------- figure 4
# The four ONE-CUE conditions, for the backup slide. No transition type exists
# with a single cue, so the only factors are load and whether the probed colour
# was a chunk member.
ONE_COND = [("C", {"B1"}, CHUNK, 0.0), ("I", {"C1"}, INDEP, 1.0),
            ("C", {"A1"}, CHUNK, 2.4), ("I", {"A2"}, INDEP, 3.4)]


def fig4(subs, outdir):
    fig, ax = plt.subplots(1, 1, figsize=(7.0, 4.6))
    for lab, cells, col, x in ONE_COND:
        vals = [B.med(r, cells) for _, r in subs]
        m, sem = mean_sem(vals)
        rounded_bar(ax, x, m, 0.62, col)
        ax.errorbar(x, m, yerr=sem, fmt="none", ecolor=INK2, elinewidth=1.4,
                    capsize=5, capthick=1.4, zorder=5)
        ax.plot(np.full(len(vals), x) + np.linspace(-.16, .16, len(vals)), vals,
                "o", color=MUTED, markersize=5, markeredgecolor=SURFACE,
                markeredgewidth=1.4, zorder=3,
                label="individual participants" if x == 0 else None)
    ax.set_xticks([c[3] for c in ONE_COND])
    ax.set_xticklabels([c[0] for c in ONE_COND], fontweight="bold")
    ax.set_ylabel("median absolute error (degrees)")
    ax.set_xlim(-0.6, 4.0)
    recessive(ax)
    ax.legend(loc="upper left", handletextpad=0.4)
    ax.annotate("3 colours\n(one triplet)", xy=(0.5, -0.145),
                xycoords=("data", "axes fraction"), ha="center", va="top",
                fontsize=9.5, color=INK2, fontweight="bold")
    ax.annotate("6 colours\n(chunk + independent)", xy=(2.9, -0.145),
                xycoords=("data", "axes fraction"), ha="center", va="top",
                fontsize=9.5, color=INK2, fontweight="bold")

    fig.suptitle("Backup: the one-cue conditions\n"
                 "(C = chunk member probed, I = independent probed)",
                 fontsize=11.5, fontweight="bold", color=INK, x=0.012, ha="left")
    fig.text(0.012, 0.015,
             "One cue only, so there is no transition type. The chunk advantage is\n"
             "present at both loads; the load x item-type interaction is not, because\n"
             "three of these four cells are at or near ceiling. " + SAMPLE_NOTE,
             fontsize=8.5, color=INK2, ha="left")
    fig.tight_layout(rect=(0, 0.10, 1, 0.90))
    save(fig, outdir, "fig4_one_cue_conditions_ERROR_ONLY")


# ------------------------------------------------------------------- figure 5
RT_CUT = 60.0   # |error| below this = the colour was retrieved, not guessed


def _rt(rows, cells, retrieved_only):
    v = [r["rt"] for r in rows if r["cell"] in cells
         and (r["ae"] < RT_CUT if retrieved_only else True)]
    return st.median(v) if v else float("nan")


def fig5(subs, outdir, retrieved_only=True):
    """Response time for the same four two-cue conditions as figure 1, so the two
    slides can sit side by side.

    Default is RETRIEVED trials only. A guess is fast, and the independent
    conditions contain more of them, so including guesses shortens exactly the
    conditions that have the most - which would work against the pattern rather
    than for it. The all-trials version shows the same ordering, slightly weaker.
    """
    fig, ax = plt.subplots(1, 1, figsize=(7.0, 4.6))
    for (lab, cells, col), x in zip(COND, XPOS):
        vals = [_rt(r, cells, retrieved_only) for _, r in subs]
        m, sem = mean_sem(vals)
        rounded_bar(ax, x, m, 0.62, col)
        ax.errorbar(x, m, yerr=sem, fmt="none", ecolor=INK2, elinewidth=1.4,
                    capsize=5, capthick=1.4, zorder=5)
        ax.plot(np.full(len(vals), x) + np.linspace(-.16, .16, len(vals)), vals,
                "o", color=MUTED, markersize=5, markeredgecolor=SURFACE,
                markeredgewidth=1.4, zorder=3,
                label="individual participants" if x == 0 else None)
    ax.set_xticks(XPOS)
    ax.set_xticklabels([c[0] for c in COND], fontweight="bold")
    ax.set_ylabel("median response time (s)")
    ax.set_xlim(-0.6, 4.0)
    recessive(ax)
    ax.legend(loc="upper left", handletextpad=0.4)
    ax.annotate("probed colour\nfrom a CHUNK", xy=(0.5, -0.145),
                xycoords=("data", "axes fraction"), ha="center", va="top",
                fontsize=9, color=CHUNK, fontweight="bold")
    ax.annotate("probed colour\nINDEPENDENT", xy=(2.9, -0.145),
                xycoords=("data", "axes fraction"), ha="center", va="top",
                fontsize=9, color=INDEP, fontweight="bold")

    fig.suptitle("Response time, two-cue trials\n"
                 "(C = chunk member, I = independent)",
                 fontsize=11.5, fontweight="bold", color=INK, x=0.012, ha="left")
    which = ("Trials where the colour was retrieved (|error| < 60\u00b0), so fast\n"
             "guesses cannot shorten the conditions that contain more of them.\n"
             if retrieved_only else
             "All trials, including guesses, which are fast.\n")
    fig.text(0.012, 0.015, which +
             "Chunk members are reported more slowly than independent colours,\n"
             "and far more accurately. " + SAMPLE_NOTE,
             fontsize=8.5, color=INK2, ha="left")
    fig.tight_layout(rect=(0, 0.13, 1, 0.90))
    save(fig, outdir, "fig5_RT_two_cue_conditions" +
         ("" if retrieved_only else "_ALL_TRIALS"))


# ------------------------------------------------------------------- figure 3
def _spread_labels(ys, gap):
    """Nudge label positions apart so participant IDs do not overprint."""
    order = sorted(range(len(ys)), key=lambda i: ys[i])
    out = list(ys)
    for k in range(1, len(order)):
        i, j = order[k], order[k - 1]
        if out[i] - out[j] < gap:
            out[i] = out[j] + gap
    return out


def fig3(subs, outdir):
    """Paired comparison. The message is that it is NOT consistent, so the right
    hand panel plots each participant's own change rather than a group line -
    a line between two condition medians would read as a paired effect that the
    individual data do not show."""
    fig, axes = plt.subplots(1, 2, figsize=(9.4, 4.4),
                             gridspec_kw={"width_ratios": [1.25, 1]})

    # --- panel A: the paired lines
    ax = axes[0]
    x = [0, 1]
    ends = [B.med(r, {"A5"}) for _, r in subs]
    span = max(ends) - min(ends)
    lab_y = _spread_labels(ends, span * 0.075)
    for (sid, rows), ly in zip(subs, lab_y):
        y = [B.med(rows, {"A4"}), B.med(rows, {"A5"})]
        ax.plot(x, y, color=MUTED, lw=1.6, marker="o", markersize=7,
                markeredgecolor=SURFACE, markeredgewidth=1.5, zorder=3)
        ax.annotate(sid, xy=(1.06, ly), color=INK2, fontsize=9,
                    va="center", ha="left")
    gm = [st.mean([B.med(r, {"A4"}) for _, r in subs]),
          st.mean([B.med(r, {"A5"}) for _, r in subs])]
    ax.plot(x, gm, color=INDEP, lw=1.8, ls=(0, (5, 3)), marker="s", markersize=8,
            markeredgecolor=SURFACE, markeredgewidth=1.4, zorder=4,
            label="mean of each condition")
    ax.set_xticks(x)
    ax.set_xticklabels(["I-I\nindependent cued first", "C-I\nchunk cued first"],
                       fontweight="bold")
    ax.set_xlim(-0.25, 1.32)
    ax.set_ylabel("median absolute error (degrees)")
    ax.set_title("Each participant", loc="left")
    recessive(ax)
    ax.legend(loc="upper left", handletextpad=0.6)

    # --- panel B: each participant's own change
    ax = axes[1]
    d = [(sid, B.med(r, {"A5"}) - B.med(r, {"A4"})) for sid, r in subs]
    d.sort(key=lambda t: t[1])
    ypos = np.arange(len(d))
    ax.axvline(0, color=INK2, lw=1.2, zorder=1)
    for y, (sid, v) in zip(ypos, d):
        col = INDEP if v > 0 else MUTED
        ax.plot([0, v], [y, y], color=col, lw=2.0, solid_capstyle="round", zorder=2)
        ax.plot([v], [y], "o", color=col, markersize=9,
                markeredgecolor=SURFACE, markeredgewidth=1.6, zorder=3)
        ax.annotate("%+.0f°" % v, xy=(v + (2.5 if v > 0 else -2.5), y),
                    color=INK2, fontsize=9, va="center",
                    ha="left" if v > 0 else "right")
    ax.set_yticks(ypos)
    ax.set_yticklabels(["sbj_%s" % s for s, _ in d])
    ax.set_xlabel("change in error, C-I minus I-I (degrees)")
    ax.set_title("Predicted direction is to the right", loc="left")
    ax.set_xlim(-42, 32)
    ax.set_ylim(-0.7, len(d) - 0.3)
    ax.xaxis.grid(True, color=GRID, linewidth=0.8)
    ax.yaxis.grid(False)
    ax.set_axisbelow(True)
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    ax.tick_params(length=3, width=0.8)

    WORD = {1: "One", 2: "Two", 3: "Three", 4: "Four", 5: "Five", 6: "Six"}
    npos = sum(1 for v in [B.med(r, {"A5"}) - B.med(r, {"A4"}) for _, r in subs] if v > 0)
    d = [B.med(r, {"A5"}) - B.med(r, {"A4"}) for _, r in subs]
    nrev = sum(1 for v in d if v < -5)          # a real reversal, not a flat line
    tail = (", %d clearly reversed" % nrev) if nrev else \
           ("; the rest are flat" if npos < len(subs) else "")
    fig.suptitle("Does cueing the chunk first cost a later independent colour? "
                 "%s of %s%s"
                 % (WORD.get(npos, str(npos)), WORD.get(len(subs), str(len(subs))).lower(), tail),
                 fontsize=11.5, fontweight="bold", color=INK, x=0.012, ha="left")
    fig.text(0.012, 0.015,
             "Both conditions probe an INDEPENDENT colour from a six-colour display "
             "and differ only in whether the first cue pointed into the learned chunk. "
             "30 trials per condition per participant. " + SAMPLE_NOTE,
             fontsize=8.5, color=INK2, ha="left")
    fig.tight_layout(rect=(0, 0.075, 1, 0.92))
    save(fig, outdir, "fig3_CI_vs_II")


def save(fig, outdir, stem):
    for ext in ("pdf", "png"):
        p = os.path.join(outdir, "%s.%s" % (stem, ext))
        fig.savefig(p, dpi=200, bbox_inches="tight")
    plt.close(fig)
    print("  wrote %s.pdf / .png" % os.path.join(outdir, stem))


def numbers(subs):
    """The values the figures show, printed so they can be quoted in the talk."""
    print("\nFIGURE 1 - two-cue conditions (mean across participants of each one's median)")
    print("  %-6s %-34s %10s %10s" % ("", "first cue -> probed", "error", "access"))
    for lab, cells, _ in COND:
        e = st.mean([B.med(r, cells) for _, r in subs])
        a = st.mean([B.access(r, cells) for _, r in subs])
        print("  %-6s %-34s %9.1f° %9.1f%%" % (lab, B.LABEL[list(cells)[0]], e, a))

    for title, series in (("FIGURE 2  - load, TWO-CUE within-set (cue structure matched)", TWO_CUE),
                          ("FIGURE 2b - load, ONE-CUE (cue structure matched)", ONE_CUE)):
        print("\n%s" % title)
        for name, _, c3, c6 in [(a, b, c, d) for a, b, c, d, _ in series]:
            e3 = st.mean([B.med(r, c3) for _, r in subs])
            e6 = st.mean([B.med(r, c6) for _, r in subs])
            a3 = st.mean([B.access(r, c3) for _, r in subs])
            a6 = st.mean([B.access(r, c6) for _, r in subs])
            print("  %-20s error %5.1f° -> %5.1f° (%+5.1f)    "
                  "access %5.1f%% -> %5.1f%% (%+5.1f)"
                  % (name, e3, e6, e6 - e3, a3, a6, a6 - a3))
        (_, _, c3c, c6c, _), (_, _, c3i, c6i, _) = series
        de = [(B.med(r, c6i) - B.med(r, c3i)) - (B.med(r, c6c) - B.med(r, c3c))
              for _, r in subs]
        da = [(B.access(r, c6c) - B.access(r, c3c)) - (B.access(r, c6i) - B.access(r, c3i))
              for _, r in subs]
        print("  load x item-type interaction, per participant:")
        print("    error  (independent steeper): %s   mean   %+5.1f   %d/%d positive"
              % (", ".join("%+6.1f" % v for v in de), st.mean(de),
                 sum(1 for v in de if v > 0), len(de)))
        print("    access (chunk flatter):       %s   mean   %+5.1f   %d/%d positive"
              % (", ".join("%+6.1f" % v for v in da), st.mean(da),
                 sum(1 for v in da if v > 0), len(da)))

    print("\nFIGURE 5 - response time, two-cue conditions")
    print("  %-10s %14s %14s" % ("", "retrieved only", "all trials"))
    for lab, cells, _ in COND:
        print("  %-10s %13.2f s %13.2f s"
              % (lab, st.mean([_rt(r, cells, True) for _, r in subs]),
                 st.mean([_rt(r, cells, False) for _, r in subs])))

    print("\nFIGURE 4 - the one-cue conditions (backup slide)")
    print("  %-34s %10s %10s" % ("", "error", "access"))
    for lab, cells, _, _ in ONE_COND:
        where = "3 colours" if list(cells)[0] in ("B1", "C1") else "6 colours"
        what = "chunk probed" if lab == "C" else "independent probed"
        print("  %-34s %9.1f\u00b0 %9.1f%%"
              % ("%s, %s" % (where, what),
                 st.mean([B.med(r, cells) for _, r in subs]),
                 st.mean([B.access(r, cells) for _, r in subs])))

    print("\nFIGURE 3 - I-I vs C-I (both probe an independent colour)")
    for sid, rows in subs:
        print("  sbj_%-4s error %5.1f° -> %5.1f° (%+6.1f)    "
              "access %5.1f%% -> %5.1f%% (%+6.1f)"
              % (sid, B.med(rows, {"A4"}), B.med(rows, {"A5"}),
                 B.med(rows, {"A5"}) - B.med(rows, {"A4"}),
                 B.access(rows, {"A4"}), B.access(rows, {"A5"}),
                 B.access(rows, {"A5"}) - B.access(rows, {"A4"})))
    d = [B.med(r, {"A5"}) - B.med(r, {"A4"}) for _, r in subs]
    print("  group mean of the per-participant error change: %+.1f°   %d/%d in the"
          " predicted direction" % (st.mean(d), sum(1 for v in d if v > 0), len(d)))


# The two load comparisons, each with the cue structure held constant so that
# only the number of colours on screen changes along x.
TWO_CUE = [("chunk,  C-C", CHUNK, {"B2"}, {"A3"}, "o"),
           ("independent,  I-I", INDEP, {"C2"}, {"A4"}, "s")]
ONE_CUE = [("chunk,  C", CHUNK, {"B1"}, {"A1"}, "o"),
           ("independent,  I", INDEP, {"C1"}, {"A2"}, "s")]


def main():
    excluded = set()
    if "--exclude" in sys.argv:
        excluded = set(sys.argv[sys.argv.index("--exclude") + 1:])
    exp, subs = load_data(excluded)
    if not subs:
        raise SystemExit("no participants found")
    # A separate folder per sample, so an N-1 set can never be mistaken for the
    # full one in a slide deck.
    stem = "behaviour_N%d" % len(subs)
    if excluded:
        stem += "_no" + "_".join(sorted(excluded))
    outdir = os.path.join(exp, "analysis", "figs", stem)
    os.makedirs(outdir, exist_ok=True)
    global SAMPLE_NOTE
    SAMPLE_NOTE = "N = %d." % len(subs)
    if excluded:
        SAMPLE_NOTE = "N = %d (%s excluded)." % (
            len(subs), ", ".join("sbj_" + e for e in sorted(excluded)))
    print("participants: %s" % ", ".join(s for s, _ in subs))
    if excluded:
        print("EXCLUDED BY REQUEST: %s" % ", ".join("sbj_" + e for e in sorted(excluded)))
    fig1(subs, outdir)
    fig2(subs, outdir, TWO_CUE, "fig2_load_two_cue",
         "Three extra colours cost independent items far more than chunk items",
         "Two-cue within-set trials throughout, so the number of cues and the "
         "transition type are identical at both loads — only the display changes. "
         "Thin lines are individual participants; bold lines are the group mean "
         "with \u00b1 1 SEM.",
         ["3 colours\n(one triplet)", "6 colours\n(chunk + independent)"])
    fig2(subs, outdir, ONE_CUE, "fig2b_load_one_cue",
         "The same comparison on one-cue trials, where load 3 is at ceiling",
         "One-cue trials throughout. Access is at or near 100% in three of the four "
         "cells, so there is little room for the item types to separate — this is "
         "a range limit, not a counter-example.",
         ["3 colours\n(one triplet)", "6 colours\n(chunk + independent)"])
    # Single-panel versions for slides: the left (error) panel alone, laid out
    # for one panel rather than cropped out of the two-panel figure.
    fig1(subs, outdir, error_only=True)
    fig2(subs, outdir, TWO_CUE, "fig2_load_two_cue",
         "Three extra colours cost independent items far more than chunk items",
         "Two-cue within-set trials throughout, so the number of cues and the "
         "transition type are identical at both loads \u2014 only the display changes. "
         "Thin lines are individual participants; bold lines are the group mean "
         "with \u00b1 1 SEM.",
         ["3 colours\n(one triplet)", "6 colours\n(chunk + independent)"],
         error_only=True)
    fig3(subs, outdir)
    fig4(subs, outdir)
    fig5(subs, outdir, retrieved_only=True)
    fig5(subs, outdir, retrieved_only=False)
    numbers(subs)


if __name__ == "__main__":
    main()
