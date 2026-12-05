# r0013 analysis pipeline

Offline analysis for the r0013 eye-tracking experiment. Nothing here touches the
experiment code — it reads saved data only.

```matlab
cd exp_2_eyeTracking
addpath('analysis/pipeline')
run_subject('88')          % ~41 s end to end
```

Outputs land in `analysis/figs/` (12 PNGs), `analysis/results/` (`.mat` per stage
plus `summary_sbj<ID>.txt`) and `analysis/report/`.

## Stages

| file | does |
|---|---|
| `paths_r0013.m` | single place that knows where data, EDFs and scratch live |
| `stage1_convert.m` | EDF → ASC (`edf2asc`) → parsed struct |
| `asc2mat.m` | ASC parser; samples, events, messages, recording blocks |
| `stage2_behaviour.m` | integrity checks, tidy trial tables, **hue rescoring** |
| `stage3_trials.m` | segments the EDF into trials, attaches geometry, AOIs, quality |
| `stage4_measures.m` | drift correction, AOI dwell, proportion-over-time, pupil |
| `stage5_microsacc.m` | Engbert & Kliegl microsaccade detection and direction |
| `figs_behaviour.m` | fig01–04 |
| `figs_eye.m` | fig05–12 |
| `run_subject.m` | driver, and writes the text summary |

Diagnostics, each runnable alone: `diag_response` (is performance above chance),
`diag_hue_mapping` (is the scoring reference correct), `diag_drift` (bias vs
scatter), `diag_sanity` (do the measures behave), `peek_msgs` (dump the marker
stream), `explore_behav` (dump every saved structure).

## Two things to know before trusting a number

**1. The saved `ResponseCheck` and `HueErrorDeg` are wrong.** The experiment
scores continuous-wheel responses against `paletteHues(TargetPoolIdx)`, but
`ColorPool` row *i* is not the colour at `paletteHues(i)`. `stage2_behaviour` recomputes both from the CIE hue of
the RGB that was actually drawn. Tables carry `correct` / `hueErrorDeg`
(corrected) alongside `correctAsRun` / `hueErrorAsRunDeg` (as saved).

**2. Gaze needs drift correction.** The session carries a systematic offset larger
than the AOI radius and the experiment runs no drift correction.
`stage4_measures` corrects each trial from the preceding ITI baselines. Turn it
off with `stage4_measures(subj, struct('driftCorrect', false))` to see the
difference; `diag_sanity` reports it.

## EDF conversion on Linux

The bundled `edf-converter-master` ships mex binaries for Windows and macOS only,
so Edf2Mat cannot run here. `stage1_convert` shells out to SR Research's own
`edf2asc`, which can be extracted from their `.deb` without a root install:

```bash
curl -O https://apt.sr-research.com/dists/release_2026/main/binary-amd64/\
api64/linuxDisplaySoftwareRelease/deb/edf2asc_5.1.607.0_amd64.deb
dpkg-deb -x edf2asc_5.1.607.0_amd64.deb /tmp/r0013_edfapi
```

`paths_r0013.m` points at `/tmp/r0013_edfapi/root/usr/bin/edf2asc`. Move it
somewhere permanent and update that line if you want it to survive a reboot.

Flags used: `-y -t -res -miss NaN`. `-res` appends per-sample resolution so
pixel measures can be converted with the tracker's own geometry; `-miss NaN`
makes track loss explicit rather than `.`.

On Windows, Edf2Mat works directly and `stage1_convert` can be pointed at it —
but note that Edf2Mat's field names differ between versions (`posX` vs `gavx`),
which is why this pipeline parses the ASC itself.

## Adding a subject

Drop the folder as `sbj_<ID>` (either at the repo root or under
`exp_2_eyeTracking/data_r0013/` — `paths_r0013` looks in both) with `LP<ID>.edf`,
`MN<ID>.edf` and the saved `.mat` files, then `run_subject('<ID>')`.

## Group report

```matlab
run_group({'51','61','62'}, {'88'})   % pooled sessions, then pilots shown for comparison only
```

Needs `run_subject` for each ID first. About 40 s; writes `results/group_*.mat`,
`figs/group/g01-g10` and `report/report_group_preliminary.html`.

| file | does |
|---|---|
| `group_eye.m` | per-subject eye data on one piecewise-aligned timeline, rescored against the item cued *at that moment*; saccades re-detected from raw samples (rig-independent); pupil cleaned and interpolated |
| `group_eyeagg.m` | condition time courses, epoch means and heatmaps for the one-cue, two-cue and cue-pair sections |
| `group_behaviour.m` | session/version comparison, |error| descriptives, mixture and swap models |
| `group_stats.m` | planned within-participant permutation tests, Holm correction, Bayesian prevalence; 3-vs-6-item x item-type interactions |
| `group_power.m` | sample size for a group study from the per-participant effects (observed and half-size effects) |
| `group_figs.m`, `make_group_report.m` | figures and the self-contained HTML |

Three things differ from the single-subject stages on purpose. Looking at uncued
items is split by item TYPE, because participants look far more at independent
items than at the chunk throughout the trial, so a set-mates-of-the-cued-item
measure mostly compares item types. Microsaccade direction uses only events that
start near the centre. And the tracker's own fixation/saccade events are never used,
since their thresholds depend on the Host PC geometry, which differs between rigs.
