# _archive — files removed from the live experiment

Nothing here is deleted, and this folder is **not** on the MATLAB path
(`setupPath.m` deliberately skips it), so nothing here can shadow a live script.

Reorganised 2026-07-28. Full pre-reorg backup: `/tmp/exp1_backup_20260728_225931.tar.gz`.

| File | Was at | Why archived |
|---|---|---|
| `superseded_r0012MainPhase.m` | `newExp/r0012MainPhase.m` | Older copy of the main-phase entry point. Byte-identical to `newExp/main.m` apart from indentation and the three Linux display lines that `main.m` adds. `main.m` (newer: Jul 27 vs Dec 31) was promoted to `r0012MainPhase.m` at the root. |
| `dead_practicePhase.m` | `newExp/practicePhase.m` | Dead code. Nothing calls it, and it calls `DesignMatrixMainr001C(1, 80)`, which does not exist anywhere in the project. The live practice block is `code/mainPhase/runPracticePhase.m`. |
| `stale_root_experimentalSettings_main.m` | `experimentalSettings_main.m` (root) | Stale duplicate of the main-phase settings. Differed from the live copy only by CRLF line endings and trailing whitespace on one line — zero functional difference. |
| `dup_root_runPracticePhase.m` | `runPracticePhase.m` (root) | Byte-identical duplicate of `newExp/runPracticePhase.m`. |
| `dup_learningPhase_ScreenSettings.m` | `newExp/learningPhase/ScreenSettings.m` | Byte-identical to `newExp/ScreenSettings.m`. The single copy now lives in `code/shared/`. |
| `dup_learningPhase_getSubjectInfo.m` | `newExp/learningPhase/getSubjectInfo.m` | Byte-identical to `newExp/getSubjectInfo.m`. The single copy now lives in `code/shared/`. |
| `unused_chunkcolorsamplefour.mat` | root | Never referenced by any `.m` file. The live colour pool is `stimuli/ChunkColorSet_new.mat`. |

## Also removed

An empty directory literally named `newExp/learningPhase..\data_r0012` (with a
Windows backslash in its name) containing empty `sbj_009/` and `sbj_00999/`
folders. It was created by the malformed `save_path` in the learning phase —
`[cur_path '..\data_r0012']`, missing a separator and using a Windows one on
Linux. It held no data files. See "Known issues" in the main README.
