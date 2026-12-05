# Experiment 3 (r0012) — Meta Chunking

MATLAB / Psychtoolbox-3 code for Experiment 3. The task has two phases, run in
order for each participant.

## Requirements

- MATLAB (tested with the local install; also parses under Octave)
- [Psychtoolbox-3](http://psychtoolbox.org/) already on the MATLAB path

## How to run

```matlab
cd chunking-pointers/exp_1
r0012LearningPhase     % 1. learning phase
r0012MainPhase         % 2. main phase — enter the same subject number
```

No paths need editing. Both entry points locate the project from their own file
location and call `setupPath.m`, which puts `code/shared`, `code/learningPhase`,
`code/mainPhase` and `stimuli` on the MATLAB path.

The two phases are normally run back to back, but the main phase can also be
started in a fresh MATLAB session — it finds the subject's folder on disk (see
"Subject folders").

The three Linux display lines at the top of each entry point
(`setenv('WAYLAND_DISPLAY')`, `Screen('Preference','ConserveVRAM',...)`) should
be commented out on Windows — they are marked in the files.

To skip the practice block, set `practiceSession = 0` before running the main phase.

## Layout

```
exp_1/
├── r0012LearningPhase.m     ENTRY POINT — phase 1
├── r0012MainPhase.m         ENTRY POINT — phase 2
├── setupPath.m              puts all code folders on the MATLAB path
│
├── code/
│   ├── shared/              used by BOTH phases
│   │   ├── ScreenSettings.m         opens the PTB window, pushes vars to base workspace
│   │   ├── getSubjectInfo.m         subject-number / age / gender / handedness dialog
│   │   ├── createSubjectFolder.m    makes data_r0012/sbj_<ID>/ (adds _1, _2… if taken)
│   │   ├── resolveSubjectFolder.m   main phase: finds that folder again on disk
│   │   ├── checkPsychtoolbox.m      optional PTB install check
│   │   └── drawAllChunks.m          draws all four chunks side by side (reminder screens)
│   │
│   ├── learningPhase/
│   │   ├── experimentalSettings.m   durations, texts, hexagon geometry, COLOUR ASSIGNMENT
│   │   ├── DesignMatrixr0012_lp.m   trial order (108 rows: 72 fixed + up to 36 remedial)
│   │   ├── encoding.m               encoding + cue screen
│   │   ├── discreteColorWheel.m     12-colour response wheel
│   │   ├── feedback.m               feedback screen, pause / ESC-quit handling
│   │   ├── drawingIntro.m           instruction screens
│   │   ├── giveShortBreak.m         break at trial 48
│   │   └── calculateAccuracy.m      per-chunk accuracy for the learning criterion
│   │
│   └── mainPhase/
│       ├── experimentalSettings_main.m            durations, texts, geometry, design matrix
│       ├── DesignMatrixMainr0012_proportionalBlocks.m   8 × 50 trials, block types
│       ├── runPracticePhase.m                     practice block (exit at ≥80% accuracy)
│       ├── drawingIntro_main.m                    instruction screens
│       ├── encoding_main.m                        encoding + first/second cue
│       ├── response_and_feedbackScreen_main.m     2AFC probe, RT, feedback, ITI
│       └── interBlockScreen.m                     between-block accuracy + block-type screen
│
├── stimuli/ChunkColorSet_new.mat    the 4 × 3 colour pool (static input)
├── ChunkColorSetSampleTemp.mat      RUNTIME ARTIFACT — see "Colour handoff" below
├── data_r0012/                      per-participant output, sbj_<ID>/
├── tools/Designmatrixvaldiation.m   standalone QA script; not part of a session
└── _archive/                        unused & superseded files, NOT on the path
```

## Colour handoff between the phases

This is the one hard coupling between the two phases:

1. `code/learningPhase/experimentalSettings.m` loads the colour pool from
   `stimuli/ChunkColorSet_new.mat`, **shuffles** the 12 colours into four
   chunks of three for this participant, and writes the result to
   - `ChunkColorSetSampleTemp.mat` at the experiment root (read by the main phase), and
   - `data_r0012/sbj_<ID>/ChunkColorSetSampleTemp.mat` (the per-participant record).
2. `code/mainPhase/experimentalSettings_main.m` loads the root copy so the main
   phase uses the same colour→chunk mapping the participant learned.

The root `ChunkColorSetSampleTemp.mat` is overwritten by every learning-phase run.
Treat it as scratch, not as data — the authoritative per-participant copy is the
one inside the subject folder.

## Subject folders

The **learning phase** creates `data_r0012/sbj_<ID>/` via `createSubjectFolder.m`.
If that name is already taken it appends `_1`, `_2`, … so an earlier run is never
overwritten.

The **main phase** does not create a folder. It asks for the same subject number
and calls `resolveSubjectFolder.m`, which finds the subject's folders on disk and
picks the most recently modified one — the folder the learning phase has just
written into. Both phases therefore end up in the same place, and the main phase
no longer depends on the learning phase still being loaded in the workspace, so
it can be started in a fresh MATLAB session.

If no folder exists for that subject number, the main phase stops with an
explicit message *before* the Psychtoolbox window opens.

## Known issues

1. **Learning-phase trial ceiling.** The loop runs `for trial = 1:200`, but the
   design matrix holds at most 108 rows. A participant who never reaches the
   accuracy criterion and exhausts the remedial trials would index past the end
   of `DesignMat`. In practice the criterion breaks the loop first.
2. `ConsentForm.pdf`, referenced by the previous README, is not in this folder.

## Output files

Written to `data_r0012/sbj_<ID>/`, prefixed `sbj_<ID>`.

### Learning phase
| File | Contents |
|---|---|
| `sbj_<ID>_r0012LearningP_.mat` | behaviour matrix |
| `sbj_<ID>_r0012LearningP.csv` | same, with column names |
| `sbj_<ID>_r0012SIandP.mat` | subject info + screen parameters |
| `sbj_<ID>_r0012LP_workspace.mat` | workspace backup |
| `ChunkColorSetSampleTemp.mat` | this participant's colour→chunk mapping |

Columns: `trial`, `ChunkRand`, `CueIndex`, `cuedColorIndex`,
`respondedColorIndex`, `ResponseCheck`, `rt`.

### Main phase
| File | Contents |
|---|---|
| `sbj_<ID>_total.mat` / `.csv` | full behavioural dataset |
| `sbj_<ID>_timing_total.mat` | trial-level event timings |
| `sbj_<ID>b_<block>.mat` | per-block behavioural backup |
| `sbj_<ID>Tb_<block>.mat` | per-block timing backup |
| `sbj_<ID>Cb_<block>.mat` | per-block colour backup |
| `sbj_<ID>ColorMeta.mat` | colours shown on every trial |
| `sbj_<ID>_DesignMatrixDefault_main.mat` | design matrix as generated, before responses |
| `sbj_<ID>_workspace.mat` | workspace backup |

Columns: `Block`, `Trial`, `ChunkX`, `ChunkY`, `Condition`, `ConditionType`,
`FirstCue`, `F_CueIndex`, `SecondCue`, `S_CueIndex`, `TargetProbe`, `Response`,
`ResponseCheck`, `RT`, `ID`, `BlockType`.

`BlockType` is 1 = between-weighted, 2 = within-weighted. Odd subject numbers get
between-weighted blocks first, even subject numbers get within-weighted first.
Within a block: 30% constant, and 50/20 or 20/50 between/within depending on type.
