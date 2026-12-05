# Experiment 4 (r0013) — Meta Chunking follow-up, WITH EYE TRACKING

MATLAB / Psychtoolbox-3 code. Follow-up to r0012 (`../exp_1`), built as a
file-for-file mirror of it so the differences are easy to follow.

**This is the eye-tracking copy of `../exp_2`.** The behavioural design is
identical — every difference is EyeLink instrumentation. See "Eye tracking" below.

Both phases are implemented. Run them in order for each participant:

```matlab
cd chunking-pointers/exp_2_eyeTracking
r0013LearningPhase     % 1. learn the two chunks
r0013MainPhase         % 2. main task — enter the same subject number
```

## What differs from r0012

| | r0012 (exp_1) | r0013 (exp_2) |
|---|---|---|
| Chunks to learn | 4 | **2** |
| Vertices | chunks 1,2 on {1,4,5}; chunks 3,4 on {2,3,6} — **overlapping**, fixed | chunk 1 on {1,2,4}; chunk 2 on {3,5,6} — **non-overlapping**, **randomly rotated per participant** |
| Colours learned | all 12 | **6** (3 per chunk) |
| Remaining 6 colours | — | reserved as the main phase's **non-chunk** material |
| Learning-phase trials | 108-row design | **54-row** design |
| Response wheel | 12 segments | 12 segments (unchanged) |
| Main-phase encoding | always two learned chunks (6 colours) | **three display types** — chunk+non-chunk (6), chunk alone (3), non-chunk alone (3) |
| Main-phase blocks | weighted block types | all blocks equivalent, conditions randomised |
| Main-phase response | 2AFC only | 2AFC (default) or colour wheel, via `responseMode` |

The two chunks sit on complementary vertex sets, so together they fill the
hexagon exactly once. Both have the same angular gap structure (60°/120°/180°),
which is also r0012's chunk shape — so chunk shape is not confounded with the
overlap manipulation.

## Vertex rotation

The whole configuration is rotated by a random number of vertices for each
participant, so the chunks do not always land on the same corners:

```
offset 0 -> chunk 1 [1 2 4]   chunk 2 [3 5 6]
offset 1 -> chunk 1 [2 3 5]   chunk 2 [4 6 1]
offset 2 -> chunk 1 [3 4 6]   chunk 2 [5 1 2]
offset 3 -> chunk 1 [4 5 1]   chunk 2 [6 2 3]
offset 4 -> chunk 1 [5 6 2]   chunk 2 [1 3 4]
offset 5 -> chunk 1 [6 1 3]   chunk 2 [2 4 5]
```

The rotation is rigid and element-wise
(`mod(baseChunkCornerSet - 1 + rotationOffset, 6) + 1`), so each chunk keeps its
shape *and* its internal colour-to-vertex mapping — only the vertices change. At
every offset the two chunks stay disjoint, still partition the hexagon, and keep
the 60°/120°/180° gap signature.

`GapsCornerSet` is derived as `ChunkCornerSet([2 1], :)` — with two chunks
partitioning the hexagon, each chunk's gaps are exactly the other chunk's
corners — so it follows the rotation automatically.

The offset is recorded in `ChunkConfig` and handed to the main phase, which must
place the chunks on the same vertices rather than re-declaring them.

## Colour pool

`stimuli/ChunkColorSet_new.mat` holds the same 12-colour pool as r0012. At the
start of the learning phase `randperm(12)` splits it per participant:

- **6 chunk colours** — 3 per chunk, learned in this phase.
- **6 non-chunk colours** — never learned. The main phase draws randomly
  composed non-chunk triplets from these on each trial.

All 12 stay on the response wheel throughout, so chance remains 1/12 and the
non-chunk colours are already familiar as distractors by the time the main phase
uses them.

## Requirements

- MATLAB
- EyeLink Developers Kit + EyeLink Toolbox (only if `eyeTrack.enabled = true`)
- [Psychtoolbox-3](http://psychtoolbox.org/) already on the MATLAB path

## How to run

```matlab
cd chunking-pointers/exp_2_eyeTracking
r0013LearningPhase
```

No paths need editing — the entry point locates the project from its own file
location and calls `setupPath.m`. The three Linux display lines at the top
(`setenv('WAYLAND_DISPLAY')`, `Screen('Preference','ConserveVRAM',...)`) should
be commented out on Windows; they are marked in the file.

## Layout

```
exp_2/
├── r0013LearningPhase.m     ENTRY POINT
├── setupPath.m              path setup; skips folders that don't exist yet
├── code/
│   ├── shared/
│   │   ├── ScreenSettings.m         opens the PTB window, pushes vars to base workspace
│   │   ├── getSubjectInfo.m         subject-number / age / gender / handedness dialog
│   │   ├── createSubjectFolder.m    makes data_r0013/sbj_<ID>/ (adds _1, _2… if taken)
│   │   ├── resolveSubjectFolder.m   main phase: finds that folder again on disk
│   │   ├── checkPsychtoolbox.m      optional PTB install check
│   │   └── drawAllChunks.m          draws every chunk side by side (reminder screens)
│   └── learningPhase/
│       ├── experimentalSettings.m   durations, texts, geometry, COLOUR SPLIT
│       ├── DesignMatrixr0013_lp.m   trial order (54 rows)
│       ├── encoding.m               encoding + cue screen
│       ├── discreteColorWheel.m     12-colour response wheel
│       ├── feedback.m               feedback screen, pause / ESC-quit handling
│       ├── drawingIntro.m           instruction screens
│       ├── giveShortBreak.m         break at trial 24
│       └── calculateAccuracy.m      per-chunk accuracy for the learning criterion
│   └── mainPhase/
│       ├── experimentalSettings_main.m         durations, texts, geometry, loads the handoff
│       ├── DesignMatrixMainr0013.m             trial plan, the ten design cells
│       ├── runPracticePhase.m                  practice block (exit at ≥80% accuracy)
│       ├── drawingIntro_main.m                 instruction screens
│       ├── encoding_main.m                     builds the display, draws both cues
│       ├── response_and_feedbackScreen_main.m  2AFC, dispatches to the wheel if selected
│       ├── responseColorWheel_main.m           wheel variant taking a target colour
│       └── interBlockScreen.m                  between-block accuracy screen
├── r0013MainPhase.m                 ENTRY POINT — main phase
├── stimuli/ChunkColorSet_new.mat    the 12-colour pool (static input)
├── ChunkColorSetSampleTemp.mat      RUNTIME ARTIFACT — see "Handoff" below
└── data_r0013/                      per-participant output, sbj_<ID>/
```

## Learning-phase trial structure

`DesignMatrixr0013_lp.m` produces 54 rows of `[trial, chunk, cueIndex]`:

```
STUDY — encoding screen shown (beginFromCue = 12)
  1-3     chunk 1 x3, cues a permutation of 1:3
  4-6     chunk 2 x3, cues a permutation of 1:3
  7-12    chunks 1 & 2 x3 each, shuffled

TEST — cue only, no encoding
  13-24   block A: each chunk x6, every (chunk,cue) pair exactly twice
  25-36   block B: same
          -> criterion checked at trial 36 over the last 12 trials (6 per chunk)

REMEDIAL
  37-42   all six (chunk,cue) pairs once, shuffled
          -> criterion checked at trial 42 over the last 6 trials (3 per chunk)
  43-54   filled at runtime, 3 trials per chunk still below criterion
```

Over rows 13–36 every (chunk,cue) combination appears exactly four times.

**Criterion:** 100% accuracy on every chunk in the check window
(`all(accuracies(:,2) == 1)`), as in r0012. The loop breaks as soon as it is met.

A short break is given at trial 24.

## Main-phase design

The screen sequence is identical to r0012:

```
two-cue:  encoding -> ISI -> first cue -> ISI -> second cue -> ISI -> response -> feedback
one-cue:  encoding -> ISI -> first cue -> ISI ->  (blank)   -> ISI -> response -> feedback
```

On one-cue trials the second-cue window is held blank for the same duration
rather than skipped, so total trial length is matched across conditions.
`secondcue_onset` is set to `NaN` on those trials.

### Three encoding displays

| `EncodingType` | Display | Vertices |
|---|---|---|
| 1 | a learned chunk **+** three non-chunk colours (6) | chunk on its learned set, non-chunk on the complementary set |
| 2 | a learned chunk alone (3) | its learned set |
| 3 | three non-chunk colours alone (3) | either set, balanced |

The non-chunk triplet is drawn without replacement from the participant's 6
non-chunk colours, **fresh on every trial**. Because the two chunks partition the
hexagon, on type 1 the non-chunk colours necessarily occupy the *other* chunk's
learned vertices — that follows from the geometry, it is not a separate choice.

### Ten design cells

```
6-COLOUR    one-cue   cue -> chunk                    A1
                      cue -> non-chunk                A2
            two-cue   chunk    -> chunk       WITHIN  A3
                      nonchunk -> nonchunk    WITHIN  A4
                      chunk    -> nonchunk    ACROSS  A5
                      nonchunk -> chunk       ACROSS  A6
3-COL CHUNK one-cue                                   B1
            two-cue   chunk -> chunk          WITHIN  B2
3-COL NON   one-cue                                   C1
            two-cue   nonchunk -> nonchunk    WITHIN  C2
```

8 blocks × 50 trials, so every cell appears exactly **5 times per block** and 40
times overall. `TrialNum` must stay a multiple of 10. On two-cue trials the
second cue always points at a *different position* than the first; the probed
colour is the last-cued position.

All blocks are equivalent — r0012's weighted block types and their instruction
screens are gone. Chunk identity (1 vs 2) and the non-chunk triplet's vertex set
are balanced 20/20 across the session within every cell, so display position is
not confounded with the chunk vs non-chunk comparison.

### Response

Set at the top of `r0013MainPhase.m`:

```matlab
responseMode = 'twoAFC';   % 'twoAFC' (default) or 'colorWheel'
```

- **`twoAFC`** — target vs foil as two dots, `a`/`d` keys, as in r0012. The foil
  is drawn uniformly from pool colours **not shown in that trial's encoding**
  (6 candidates on 6-colour trials, 9 on 3-colour trials).
- **`colorWheel`** — the 12-segment wheel, adapted from the learning phase.

Both modes write `Response`, `ResponseCheck`, `RT` and `RespondedColorIndex`, so
analysis code never has to branch on mode.

### Main-phase columns

```
 1 Block             10 SecondCueIndex   (1-3)
 2 Trial             11 TransitionType   (0 one-cue, 1 within, 2 across)
 3 EncodingType      12 TargetProbe      (0/1, target side in 2AFC)
 4 ChunkID           13 Response
 5 NonChunkSet       14 ResponseCheck
 6 CueCount          15 RT
 7 FirstCueTarget    16 ID
 8 FirstCueIndex     17 TargetColorIndex     (pool index 1-12)
 9 SecondCueTarget   18 RespondedColorIndex  (pool index 1-12)
```

`ChunkID` is 0 on non-chunk-only trials; `NonChunkSet` is 0 when no non-chunk
material is shown; `*CueTarget` is 1 = chunk, 2 = non-chunk.

Per-trial colour detail — which three non-chunk colours were drawn, the encoding
matrix, cue and foil colours — goes to `data_Colors` and is saved as
`sbj_<ID>ColorMeta.mat`.

## Handoff to the main phase

`code/learningPhase/experimentalSettings.m` writes `ChunkColorSetSampleTemp.mat`
to the experiment root **and** to the subject folder. Unlike r0012 it carries two
variables:

| Variable | Contents |
|---|---|
| `ChunkColorSet` | 1×2 cell of 3×3 — the two learned chunks (same shape as r0012 used) |
| `ColorAssignment` | struct with the full colour split, see below |
| `ChunkConfig` | struct with this participant's vertex geometry |

```
ColorAssignment.ChunkColorSet    1x2 cell of 3x3  — learned chunks
ColorAssignment.NonChunkColors   6x3              — main-phase non-chunk pool
ColorAssignment.chunkIdx         2x3              — pool indices, row = chunk
ColorAssignment.nonChunkIdx      1x6              — pool indices
ColorAssignment.ColorPool        12x3             — canonical pool order

ChunkConfig.baseChunkCornerSet   2x3              — [1,2,4; 3,5,6] before rotation
ChunkConfig.rotationOffset       scalar 0..5      — vertices rotated for this participant
ChunkConfig.ChunkCornerSet       2x3              — the vertices actually used
ChunkConfig.GapsCornerSet        2x3              — each chunk's gaps
```

`ColorPool(chunkIdx(i,:), :)` reconstructs `ChunkColorSet{i}`, so the whole split
is recoverable from the file alone. The main phase must take `ChunkCornerSet`
from `ChunkConfig` — it is participant-specific and cannot be hardcoded the way
r0012 did.

The root copy is overwritten by every learning-phase run — treat it as scratch.
The authoritative per-participant copy is the one inside the subject folder.

## Output files

Written to `data_r0013/sbj_<ID>/`, prefixed `sbj_<ID>`.

### Learning phase

| File | Contents |
|---|---|
| `sbj_<ID>_r0013LearningP_.mat` | behaviour matrix |
| `sbj_<ID>_r0013LearningP.csv` | same, with column names |
| `sbj_<ID>_r0013SIandP.mat` | subject info + screen parameters (`p`, incl. `p.ColorAssignment`) |
| `sbj_<ID>_r0013LP_workspace.mat` | workspace backup |
| `ChunkColorSetSampleTemp.mat` | this participant's colour split |

Columns: `trial`, `ChunkRand`, `CueIndex`, `cuedColorIndex`,
`respondedColorIndex`, `ResponseCheck`, `rt`.

`cuedColorIndex` and `respondedColorIndex` are indices into the canonical
12-colour pool, so responses that land on a non-chunk colour are recorded
distinguishably.

### Main phase

| File | Contents |
|---|---|
| `sbj_<ID>_total.mat` / `.csv` | full behavioural dataset, 18 columns |
| `sbj_<ID>_timing_total.mat` | trial-level event timings |
| `sbj_<ID>b_<block>.mat` | per-block behavioural backup |
| `sbj_<ID>Tb_<block>.mat` | per-block timing backup |
| `sbj_<ID>Cb_<block>.mat` | per-block colour backup |
| `sbj_<ID>ColorMeta.mat` | per-trial colour detail (`data_Colors`) |
| `sbj_<ID>_DesignMatrixDefault_main.mat` | trial plan as generated, before responses |
| `sbj_<ID>_workspace.mat` | workspace backup |

## Eye tracking

SR Research EyeLink. Both phases record. Configuration sits at the top of each
entry point:

```matlab
eyeTrack.enabled = true;      % set false to run behaviour only
eyeTrack.mode = 0;            % 1 = remote (RTABLER), 0 = chin rest (MTABLER)
eyeTrack.calibration = 'HV9'; % 'HV5' = 5-point, 'HV9' = 9-point
eyeTrack.filePrefix = 'LP';   % 'LP' learning phase, 'MN' main phase
```

**If the tracker is missing or fails to initialise the experiment continues in
behavioural-only mode** — every `eyeTrack*` helper becomes a no-op. Losing the
tracker never costs a participant. `eyeTrackCleanup` runs after all behavioural
saves for the same reason.

### Structure

| Helper (`code/shared/`) | Role |
|---|---|
| `eyeTrackSetup.m` | connect, configure, open the EDF; degrades gracefully on failure |
| `eyeTrackCalibrate.m` | `EyelinkDoTrackerSetup`, then offline + clear host screen |
| `eyeTrackStart.m` / `eyeTrackStop.m` | per-trial `StartRecording` / `StopRecording` |
| `eyeTrackMessage.m` | write an event marker; no-op when tracking is off |
| `eyeTrackLogGeometry.m` | log the participant's rotated hexagon into the EDF |
| `eyeTrackCleanup.m` | close the EDF, download it, shut down |

Recording is started and stopped **per trial**. Calibration runs **before every
block** in the main phase, and at the start plus after the trial-24 break in the
learning phase.

### EDF files

Named `<prefix><SbjNo>.edf` (8-char limit), downloaded into the participant's
folder alongside their behavioural data — so `data_r0013/sbj_<ID>/` holds
`LP<ID>.edf` and `MN<ID>.edf`. An existing EDF is moved aside with a timestamp
rather than overwritten. If the download fails the file is still on the Host PC
and the console says so.

### Event markers

Logged once at the start of each phase, so each EDF is self-contained for
offline AOI scoring — the hexagon is **rotated per participant**, so gaze cannot
be mapped to items without this:

```
DISPLAY_COORDS <x1> <y1> <x2> <y2>
HEX_CENTER <x> <y>        HEX_RADIUS <r>
VERTEX_POS <1..6> <x> <y>
ROTATION_OFFSET <k>
CHUNK_CORNERS <chunk> <v1> <v2> <v3>
```

Per trial, main phase:

```
BLOCK <n>            TRIAL_START <trial>
ENCODING_TYPE <1|2|3>    CHUNK_ID <0|1|2>    NONCHUNK_SET <0|1|2>
CUE_COUNT <1|2>      FIRST_CUE <target> <index>    SECOND_CUE <target> <index>
TRANSITION_TYPE <0|1|2>
ITEM_POS <set> <slot> <poolIdx> <x> <y>      set: 1 = chunk, 2 = nonchunk
ENCODING_ONSET -> RETENTION_ONSET -> FIRSTCUE_ONSET <x> <y>
  -> CUEINTERVAL_ONSET -> SECONDCUE_ONSET <x> <y> | SECONDCUE_SKIPPED
  -> PRERESPONSE_ISI_ONSET -> RESPONSE_ONSET -> FEEDBACK_ONSET -> ITI_ONSET
TRIAL_CORRECT <0|1>  RESPONSE_RT <ms>
TARGET_COLOR_INDEX <1-12>    RESPONDED_COLOR_INDEX <1-12>
TRIAL_END <trial>
```

Practice trials carry `PRACTICE 1` so they can be excluded.

Per trial, learning phase: `TRIAL_START`, `CHUNK`, `CUE_INDEX`,
`ENCODING_SHOWN <0|1>`, `ENCODING_ONSET`, `RETENTION_ONSET`, `CUE_ONSET <x> <y>`,
`PRERESPONSE_ISI_ONSET`, `RESPONSE_ONSET`, `FEEDBACK_ONSET`, `ITI_ONSET`,
`CUED_COLOR_INDEX`, `RESPONDED_COLOR_INDEX`, `TRIAL_CORRECT`, `RESPONSE_RT`,
`TRIAL_END`.

Markers are sent immediately after the `Screen('Flip')` they refer to.

### Path safety

Both this tree and `../exp_2` use identical filenames. `setupPath.m` now
**removes any sibling experiment tree from the path** before adding its own, so
whichever entry point you run always uses its own code regardless of what was
loaded earlier in the session. Without this, the tree added last silently won.

## Open questions

- Whether the 2AFC foil should be constrained to the target's own category
  (chunk vs non-chunk) rather than drawn uniformly from all non-encoded colours.
- Practice-block length and its exit criterion currently mirror r0012
  (2 x TrialNum trials, exit at >= 80%).
