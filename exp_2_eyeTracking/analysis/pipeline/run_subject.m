function run_subject(subj)
% Driver: EDF -> tables -> measures -> figures -> stats dump.
%
%   run_subject('88')
%
% Stage 1 needs edf2asc. On Linux it is not installed system-wide; extract it
% from SR Research's .deb without root (see stage1_convert for the commands)
% and point paths_r0013 at it.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
t0 = tic;

stage1_convert(subj);
stage2_behaviour(subj);
stage3_trials(subj);
diag_drift(subj);
stage4_measures(subj);
stage5_microsacc(subj);
stage6_mousetrace(subj);
stage7_lumcontrol(subj);
figs_behaviour(subj);
figs_eye(subj);
figs_mouse(subj);

dumpStats(subj);
make_report(subj);
fprintf('\nAll stages complete in %.0f s. Figures in %s\n', toc(t0), P.figDir);
end

function dumpStats(subj)
P = paths_r0013(subj);
out = fullfile(P.resDir, sprintf('summary_sbj%s.txt', P.subj));
fid = fopen(out, 'w');
c = onCleanup(@() fclose(fid));

B  = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
T  = getfield(load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj))), 'T');
R  = getfield(load(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj))), 'R');
MS = getfield(load(fullfile(P.resDir, sprintf('microsacc_sbj%s.mat', P.subj))), 'MS');
D  = getfield(load(fullfile(P.resDir, sprintf('drift_sbj%s.mat', P.subj))), 'D');
ST = getfield(load(fullfile(P.resDir, sprintf('stats_behaviour_sbj%s.mat', P.subj))), 'ST');
M = B.main; H = fig_helpers();

p = @(varargin) fprintf(fid, varargin{:});
p('r0013 pilot summary - subject %s\ngenerated %s\n', P.subj, datestr(now)); %#ok<TNOW1,DATST>
p('%s\n', repmat('=', 1, 70));

p('\n[SESSION]\n');
p('  learning trials      %d (criterion reached)\n', height(B.learn));
p('  practice trials      %d\n', height(B.practice));
% Describe what this session ACTUALLY contains. The parenthetical used to be
% the literal string "(blocks 1-3 complete, 1 trial of block 4)", which was true
% of the sbj_88 pilot and printed unconditionally for everyone after it.
blk = unique(M.block)';
nPer = arrayfun(@(b) sum(M.block == b), blk);
if numel(blk) > 0 && all(nPer == nPer(1))
    p('  main trials          %d (%d blocks x %d trials)\n', height(M), numel(blk), nPer(1));
else
    p('  main trials          %d (blocks %s, last block %d trials)\n', ...
        height(M), mat2str(blk), nPer(end));
end
p('  tracker              %s, %g Hz, %s\n', strtrim(T.hdr.trackerVersion), ...
    T.hdr.sampleRate, T.hdr.eyesRecorded);
p('  palette              %s, background %.4f sRGB\n', B.cfg.paletteName, B.cfg.p.grey);
p('  rotationOffset       %d; chunk1 = [%s], chunk2 = [%s]\n', B.cfg.rotationOffset, ...
    num2str(B.cfg.ChunkCornerSet(1,:)), num2str(B.cfg.ChunkCornerSet(2,:)));

p('\n[INTEGRITY]\n');
fn = fieldnames(B.qc);
for i = 1:numel(fn)
    p('  [%s] %-24s %s\n', tern(B.qc.(fn{i}).ok,' ok ','FAIL'), fn{i}, B.qc.(fn{i}).msg);
end

p('\n[BEHAVIOUR - main phase, rescored against true drawn hues]\n');
p('  hit rate (|err| <= %g deg)   %.3f   [as run: %.3f]\n', ...
    B.cfg.p.continuousToleranceDeg, mean(M.correct), mean(M.correctAsRun));
p('  mean |hue error|             %.1f deg   [as run: %.1f]\n', ...
    mean(abs(M.hueErrorDeg),'omitnan'), mean(abs(M.hueErrorAsRunDeg),'omitnan'));
mx = ST.mixture.all;
p('  mixture: SD %.1f deg, guess rate %.2f\n', mx.sdDeg, mx.guessRate);
p('  median RT                    %.2f s\n', median(M.rt));
p('  swaps: %d on probe, %d on another shown item, %d on neither\n', ...
    sum(M.matchedItem==1), sum(M.matchedItem==0), sum(isnan(M.matchedItem)));
p('\n  by set size:\n');
for et = [2 3 1]
    k = M.encodingType == et;
    nm = {'6 mixed','3 chunk','3 non-chunk'};
    p('    %-12s n=%3d  hit %.3f  mean|err| %5.1f deg  SD %.1f  guess %.2f\n', ...
        nm{(et==1)+(et==2)*2+(et==3)*3}, sum(k), mean(M.correct(k)), ...
        mean(abs(M.hueErrorDeg(k)),'omitnan'), ...
        subsref(H.mixtureFit(M.hueErrorDeg(k)), substruct('.','sdDeg')), ...
        subsref(H.mixtureFit(M.hueErrorDeg(k)), substruct('.','guessRate')));
end
p('\n  by probed item type:\n');
for v = [1 0]
    k = M.probedIsChunk == v;
    p('    %-12s n=%3d  hit %.3f  mean|err| %5.1f deg\n', ...
        tern(v==1,'chunk','non-chunk'), sum(k), mean(M.correct(k)), ...
        mean(abs(M.hueErrorDeg(k)),'omitnan'));
end
p('\n  by design cell:\n');
for i = 1:height(ST.cells)
    p('    %-3s n=%3d  hit %.3f  mean|err| %5.1f  medRT %.2f s\n', ...
        char(ST.cells.cell(i)), ST.cells.n(i), ST.cells.hitRate(i), ...
        ST.cells.meanAbsErr(i), ST.cells.medianRT(i));
end
p('\n  learning phase: %d trials, hit %.3f, last 12 = %.3f\n', ...
    height(B.learn), mean(B.learn.correct), mean(B.learn.correct(end-11:end)));
p('  practice:       %d trials, hit %.3f (rescored)\n', ...
    height(B.practice), mean(B.practice.correct));

p('\n[EYE DATA QUALITY]\n');
q = T.qual;
p('  valid gaze samples   median %.1f%%, min %.1f%%, %d trials < 80%%\n', ...
    median(q.pctValid), min(q.pctValid), sum(q.pctValid < 80));
p('  blinks               %.2f per trial, median %.0f ms\n', ...
    mean(q.nBlink), median(q.medBlinkDur,'omitnan'));
p('  fixations            %.1f per trial\n', mean(q.nFix));
p('  EDF messages lost    %d across %d bursts, %d/%d trials affected\n', ...
    T.msgLoss.totalLost, T.msgLoss.nBursts, T.msgLoss.nTrialsAffected, T.msgLoss.nMainTrials);
p('  baseline offset      median %.2f deg, bias vector [%+.2f %+.2f] deg (mag %.2f)\n', ...
    D.medianOffsetDeg, D.meanVectorDeg, D.meanVectorMag);
p('  systematic ratio     %.2f (1 = pure bias, 0 = pure scatter)\n', D.systematicRatio);
p('  drift                %+.3f deg/min horizontal (r = %+.2f, p = %.2g)\n', ...
    D.driftPerMin(1), D.rTimeX, D.pTimeX);
p('  px/deg               %.2f (screenCal) vs %.2f (tracker) - %.0f%% disagreement\n', ...
    T.geom.pxPerDeg_screenCal, T.geom.pxPerDeg_tracker, ...
    100*abs(T.geom.pxPerDeg_screenCal - T.geom.pxPerDeg_tracker)/T.geom.pxPerDeg_tracker);

p('\n[GAZE - dwell proportion by AOI and window, drift corrected]\n');
p('  %-13s', 'window'); p('%12s', R.cats{:}); p('\n');
for w = 1:numel(R.win)
    p('  %-13s', R.win(w).name);
    for k = 1:numel(R.cats), p('%12.4f', mean(R.dwell(:,w,k),'omitnan')); end
    p('\n');
end
w = find(strcmp({R.win.name},'cueInterval'));
% The window length is the session's own cueInterval, not a hardcoded 800 ms -
% it has been 1.4 s since 2026-08-17 and the label said 800 regardless.
cueMs = 1000 * B.cfg.p.durations.cueInterval;
p('\n  cue interval: %.2f fixations per %.0f ms; probed AOI entered on %d/%d trials\n', ...
    mean(R.nFixWin(:,w),'omitnan'), cueMs, ...
    sum(~isnan(R.entryProbedMs(:,w))), size(R.entryProbedMs,1));

p('\n[PUPIL]\n');
t = R.pupilT;
segs = {'encoding 0-2000', t>=0 & t<2000; 'retention 2000-2800', t>=2000 & t<2800; ...
        'post-cue 2950-3750', t>=2950 & t<3750};
grp = {'chunk probed', R.meta.probedIsChunk==1; 'non-chunk probed', R.meta.probedIsChunk==0; ...
       'one cue', R.meta.cueCount==1; 'two cues', R.meta.cueCount==2; ...
       'correct', R.meta.correct==1; 'incorrect', R.meta.correct==0; ...
       '6 items', R.meta.encodingType==1; '3 items', R.meta.encodingType~=1};
p('  mean baseline-corrected pupil (a.u., area)\n');
p('  %-20s', 'group'); for i=1:size(segs,1), p('%22s', segs{i,1}); end; p('\n');
for gi = 1:size(grp,1)
    p('  %-20s', grp{gi,1});
    for si = 1:size(segs,1)
        p('%22.1f', mean(mean(R.pupil(grp{gi,2}, segs{si,2}), 2, 'omitnan'), 'omitnan'));
    end
    p('\n');
end
p('  encoding-display luminance range across trials: %.4f (%.2f%% of mean)\n', ...
    max(R.meta.lumEncoding)-min(R.meta.lumEncoding), ...
    100*(max(R.meta.lumEncoding)-min(R.meta.lumEncoding))/mean(R.meta.lumEncoding,'omitnan'));

p('\n[MICROSACCADES]\n');
p('  %d detected, %.2f per trial, median amplitude %.2f deg, median duration %.0f ms\n', ...
    height(MS.events), mean(MS.perTrial.nMS), median(MS.events.ampDeg), median(MS.events.dur));
p('  cue interval direction: %d toward vs %d away from probed vertex, p = %.3f\n', ...
    MS.cueIntervalBias.toward, MS.cueIntervalBias.away, MS.cueIntervalBias.p);

fprintf('  wrote %s\n', out);
end

function v = tern(c,a,b), if c, v=a; else, v=b; end, end
