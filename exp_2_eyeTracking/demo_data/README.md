# Demo data: one participant

The study is not published yet, so this repository shares **the behavioural data
of a single participant** as a demo. It shows exactly what the experiment
writes. The full data set will be released with the paper, so stay tuned for
updates.

The participant ID has been recoded to `1`. The files contain no demographic
information, and no eye-tracking recordings (EDF) are included.

| file | what it is |
|---|---|
| `demo_learning_phase.csv` | learning phase, one row per trial: `trial`, `ChunkRand`, `CueIndex`, `cuedColorIndex`, `respondedColorIndex`, `ResponseCheck`, `rt` |
| `demo_main_phase.csv` | main phase, one row per trial (6 blocks × 42 trials): display type, cued positions and colours, transition type, response, accuracy, RT, and hue error on the continuous colour wheel |

Colour indices refer to the 12-colour pool, so a response that lands on a
non-chunk colour can be told apart from one that lands on a chunk colour.
`FirstCueVertex` and `SecondCueVertex` name hexagon vertices. They are the join
key to gaze data. Column meanings are documented in
[`../README.md`](../README.md) under "Output files" and in
`code/mainPhase/DesignMatrixMainr0013.m`.
