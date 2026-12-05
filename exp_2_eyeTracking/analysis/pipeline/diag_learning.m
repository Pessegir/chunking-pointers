function diag_learning(subj)
%DIAG_LEARNING  Why did the learning phase not reach criterion?
%
% The criterion is 100% correct on BOTH chunks over the checking window
% (r0013LearningPhase.m: `all(accuracies(:,2) == 1)`). That is strict enough
% that "did not reach criterion" and "did not learn" are different claims, and
% this separates them.

if nargin < 1, subj = '51'; end
P = paths_r0013(subj);
B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B'); %#ok<GFLD>
L = B.learn;

fprintf('\n=== LEARNING PHASE, subject %s ===\n', P.subj);
fprintf('  %d trials run of 54 planned. Criterion is 100%% per chunk.\n\n', height(L));

% What the code actually checks, replayed
fprintf('  checkpoint accuracies as the experiment computed them:\n');
cps = [36 42 45 48 51 54];
for cp = cps
    if height(L) < cp, continue; end
    if cp == 36, w = cp-11:cp; else, w = cp-5:cp; end
    a1 = mean(L.correct(L.trial >= w(1) & L.trial <= w(end) & L.chunkID == 1));
    a2 = mean(L.correct(L.trial >= w(1) & L.trial <= w(end) & L.chunkID == 2));
    pass = (a1 == 1) && (a2 == 1);
    fprintf('    trial %2d, window %2d-%2d:  chunk1 %.2f  chunk2 %.2f   %s\n', ...
        cp, w(1), w(end), a1, a2, ternary(pass, 'PASS', 'fail'));
end

fprintf('\n  overall: %.2f correct (%d/%d)\n', mean(L.correct), sum(L.correct), height(L));
fprintf('  study phase (1-12, encoding shown):  %.2f\n', mean(L.correct(L.trial <= 12)));
fprintf('  test phase  (13-36, cue only):       %.2f\n', mean(L.correct(L.trial > 12 & L.trial <= 36)));
fprintf('  remedial    (37+):                   %.2f\n', mean(L.correct(L.trial > 36)));

fprintf('\n  by chunk:      chunk1 %.2f (n=%d)   chunk2 %.2f (n=%d)\n', ...
    mean(L.correct(L.chunkID==1)), sum(L.chunkID==1), ...
    mean(L.correct(L.chunkID==2)), sum(L.chunkID==2));
fprintf('  by cue slot:   ');
for c = 1:3
    fprintf('slot%d %.2f (n=%d)   ', c, mean(L.correct(L.cueIndex==c)), sum(L.cueIndex==c));
end
fprintf('\n');

% Last 12 and last 6, the windows the criterion cares about
for w = [12 6]
    k = L.trial > height(L) - w;
    fprintf('  last %2d trials: %.2f overall', w, mean(L.correct(k)));
    miss = L(k & L.correct == 0, :);
    if isempty(miss)
        fprintf('   - no errors\n');
    else
        fprintf('   - %d error(s) on chunk %s, slot %s\n', height(miss), ...
            mat2str(miss.chunkID'), mat2str(miss.cueIndex'));
    end
end

% How close was it? One error is the difference between pass and fail.
lastSix = L(L.trial > height(L)-6, :);
nErr = sum(lastSix.correct == 0);
fprintf('\n  VERDICT: %d error(s) in the final 6 trials.\n', nErr);
if nErr == 0
    fprintf('  (criterion would have passed - check the checkpoint schedule)\n');
elseif nErr <= 1
    fprintf('  A single slip fails a 100%% criterion. This is "criterion is strict",\n');
    fprintf('  not "the participant did not learn".\n');
else
    fprintf('  Multiple errors late in the phase - genuine learning failure.\n');
end

% Does main-phase performance agree that the chunks were learned?
M = B.main;
ch = M.probedIsChunk == 1; nc = M.probedIsChunk == 0;
fprintf('\n  MAIN PHASE says about the same chunks:\n');
fprintf('    chunk probed      %.3f hit, %.1f deg error (n=%d)\n', ...
    mean(M.correct(ch)), mean(abs(M.hueErrorDeg(ch)),'omitnan'), sum(ch));
fprintf('    non-chunk probed  %.3f hit, %.1f deg error (n=%d)\n', ...
    mean(M.correct(nc)), mean(abs(M.hueErrorDeg(nc)),'omitnan'), sum(nc));
b1 = M.encodingType == 2; b3 = M.encodingType == 3;
fprintf('    3 chunk only      %.3f hit, %.1f deg error (n=%d)\n', ...
    mean(M.correct(b1)), mean(abs(M.hueErrorDeg(b1)),'omitnan'), sum(b1));
fprintf('    3 non-chunk only  %.3f hit, %.1f deg error (n=%d)\n', ...
    mean(M.correct(b3)), mean(abs(M.hueErrorDeg(b3)),'omitnan'), sum(b3));
fprintf('  If the chunk advantage is present here, the chunks WERE learned\n');
fprintf('  well enough to use, whatever the learning-phase criterion said.\n\n');
end

function v = ternary(c,a,b), if c, v=a; else, v=b; end, end
