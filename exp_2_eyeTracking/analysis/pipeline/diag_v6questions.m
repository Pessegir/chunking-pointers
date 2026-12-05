function diag_v6questions(subj)
%DIAG_V6QUESTIONS  Evidence for the two v6x design decisions.
%
%   1. Did the chunk advantage GROW across the main phase? If it did, the
%      learning phase is under-training and the main phase is finishing the job,
%      which means early and late blocks are not measuring the same thing.
%
%   2. Does the control block contain a condition-specific light reflex at all?
%      If the conditions do not differ there, there is nothing to subtract and
%      the block is 10 minutes buying noise.

if nargin < 1, subj = '51'; end
P = paths_r0013(subj);
g = @(f,v) getfield(load(fullfile(P.resDir, sprintf(f, P.subj))), v); %#ok<GFLD>
B = g('behaviour_sbj%s.mat','B'); M = B.main;

%% ---- 1. is the chunk advantage still growing? -------------------------
fprintf('\n=== 1. DID LEARNING CONTINUE INTO THE MAIN PHASE? ===\n');
fprintf('  block   chunk hit   non-chunk hit   advantage   chunk |err|\n');
bl = unique(M.block)'; adv = nan(size(bl)); errC = nan(size(bl));
for i = 1:numel(bl)
    k = M.block == bl(i);
    c = M.correct(k & M.probedIsChunk == 1);
    n = M.correct(k & M.probedIsChunk == 0);
    adv(i) = mean(c) - mean(n);
    errC(i) = mean(abs(M.hueErrorDeg(k & M.probedIsChunk == 1)), 'omitnan');
    fprintf('    %d       %.3f        %.3f          %+.3f        %.1f deg\n', ...
        bl(i), mean(c), mean(n), adv(i), errC(i));
end
[r, p] = corr(bl(:), adv(:), 'rows','complete');
fprintf('\n  advantage vs block:  r = %+.2f, p = %.3f\n', r, p);
[re, pe] = corr(bl(:), errC(:), 'rows','complete');
fprintf('  chunk error vs block: r = %+.2f, p = %.3f\n', re, pe);
h1 = M.block <= max(bl)/2; h2 = ~h1;
a1 = mean(M.correct(h1 & M.probedIsChunk==1)) - mean(M.correct(h1 & M.probedIsChunk==0));
a2 = mean(M.correct(h2 & M.probedIsChunk==1)) - mean(M.correct(h2 & M.probedIsChunk==0));
fprintf('  first half advantage %+.3f  ->  second half %+.3f\n', a1, a2);
if pe < 0.1 && re < 0
    fprintf('  >> chunk error is still FALLING. Learning is continuing into the\n');
    fprintf('     main phase, so early and late blocks are not equivalent.\n');
elseif p < 0.1 && r > 0
    fprintf('  >> the advantage is still GROWING across blocks.\n');
else
    fprintf('  >> no reliable trend. The chunks were stable by block 1.\n');
end

%% ---- 2. is there anything in the control block to subtract? -----------
fprintf('\n=== 2. IS THERE A CONDITION-SPECIFIC REFLEX TO SUBTRACT? ===\n');
lcF = fullfile(P.resDir, sprintf('lumcontrol_sbj%s.mat', P.subj));
if ~isfile(lcF), fprintf('  no control block for this subject\n'); return; end
LC = g('lumcontrol_sbj%s.mat','LC');
if ~LC.available, fprintf('  control block not usable\n'); return; end

v = LC.validMask;
t = LC.t(v);
R = LC.reflex(:, v);
ok = ~all(isnan(R), 2);
fprintf('  groups with an estimate: %d\n', sum(ok));

% Between-condition spread against within-condition noise, over the window
between = std(R(ok,:), 0, 1, 'omitnan');
fprintf('  between-condition spread of the reflex: mean %.1f a.u., peak %.1f\n', ...
    mean(between,'omitnan'), max(between));
fprintf('  split-half r per group: %s\n', mat2str(round(LC.splitR(ok)',2)));

% What the logged luminance says the reflex COULD be
Rm = g('measures_sbj%s.mat','R');
lum = Rm.meta.lumEncoding;
fprintf('\n  logged display luminance across trials: range %.4f (%.2f%% of mean)\n', ...
    max(lum)-min(lum), 100*(max(lum)-min(lum))/mean(lum,'omitnan'));
fprintf('  by display type: ');
dnames = {'6col','chunk','indep'};
for e = 1:3
    fprintf('%s %.4f   ', dnames{e}, mean(lum(Rm.meta.encodingType==e),'omitnan'));
end
fprintf('\n');

fprintf('\n  READ: if the between-condition spread is comparable to the\n');
fprintf('  within-condition noise (low split-half r), the control block is\n');
fprintf('  estimating noise, not a reflex - and the fix is not more trials of\n');
fprintf('  the same thing, it is either more trials PER GROUP or dropping it.\n');

% What n would be needed for a usable estimate
for gi = find(ok)'
    r0 = LC.splitR(gi);
    if isnan(r0) || r0 <= 0, continue; end
    % Spearman-Brown: to reach r_target from a half-length r0
    full = 2*r0/(1+r0);
    need = LC.n(gi) * (0.7*(1-full)) / max(full*(1-0.7), eps);
    fprintf('  group %d: full-length r %.2f, would need ~%.0f trials for r = 0.7\n', ...
        gi, full, need);
end
fprintf('\n');
end
