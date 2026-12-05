function liveCheck(subj, blk)
%LIVECHECK  Where is the time going, from data already saved mid-session.
%
%   liveCheck('101')        newest block found
%   liveCheck('101', 1)     a specific block
%
% SAFE TO RUN WHILE THE EXPERIMENT IS RUNNING. It only reads the per-block .mat
% files r0013MainPhase writes at the end of each block. Run it in a SECOND MATLAB
% instance - do not touch the one running the participant.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
if nargin < 2
    f = dir(fullfile(P.dataDir, ['sbj_' P.subj 'b_*.mat']));
    n = cellfun(@(x) sscanf(x, ['sbj_' P.subj 'b_%d.mat']), {f.name});
    blk = max(n);
end

D = load(fullfile(P.dataDir, sprintf('sbj_%sb_%d.mat', P.subj, blk)));
T = load(fullfile(P.dataDir, sprintf('sbj_%sTb_%d.mat', P.subj, blk)));
DM = D.DesignMatrix_main; TM = T.data_timing;

done = find(DM(:,15) > 0);
rt = DM(done, 15);
onset = TM(done, 1);
trialDur = diff(onset);                    % real wall clock, trial to trial

fixed = 6.20;                              % 0.5+2.0+0.8+.15+1.4+.15+0.2+1.0
fprintf('\n=== subject %s, through block %d: %d trials ===\n', P.subj, blk, numel(done));
fprintf('  RESPONSE TIME   median %.2f s   mean %.2f   p90 %.2f   max %.2f\n', ...
    median(rt), mean(rt), prctile(rt,90), max(rt));
fprintf('  trial to trial  median %.2f s   (fixed display is %.2f s)\n', ...
    median(trialDur), fixed);
fprintf('  unexplained     %.2f s per trial beyond fixed + response\n', ...
    median(trialDur) - fixed - median(rt));

fprintf('\n  where the time goes, per trial:\n');
fprintf('    fixed display   %5.2f s  %3.0f%%\n', fixed, 100*fixed/median(trialDur));
fprintf('    response        %5.2f s  %3.0f%%\n', median(rt), 100*median(rt)/median(trialDur));

blockMin = sum(trialDur)/60;
fprintf('\n  this block: %.1f min of trials\n', blockMin);
fprintf('  if RT held: %.0f min per remaining block\n', blockMin);
for stop = (blk+1):6
    fprintf('    stop after block %d -> %.0f more min of trials (+~2 min calibration each)\n', ...
        stop, (stop-blk)*blockMin);
end

fprintf('\n  ACCURACY so far: %.0f%% within tolerance, mean |error| %.0f deg\n', ...
    100*mean(DM(done,14)), mean(abs(DM(done,24))));
fprintf('  (if accuracy is high AND RT is long, they are being over-careful -\n');
fprintf('   telling them to answer faster costs little)\n\n');
end
