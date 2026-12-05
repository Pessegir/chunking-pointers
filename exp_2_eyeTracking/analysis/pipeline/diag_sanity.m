function diag_sanity(subj)
% Sanity checks that must hold before any of the measures mean anything.
%
%  1. During encoding, gaze should be on the items far more than on empty
%     vertices - the items are physically there. If this fails, the AOI
%     geometry or the drift correction is wrong, not the hypothesis.
%  2. Drift correction should INCREASE time near the fixation circle during
%     the cue windows, where the circle is on screen and being looked at.
%  3. The pupil should show a light reflex: constriction after encoding
%     onset (dots appear) relative to the blank fixation baseline.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
S = load(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj))); R = S.R;
cats = R.cats; win = R.win;

fprintf('\n--- dwell proportion by window (all trials, drift-corrected) ---\n');
fprintf('%-13s', 'window');
fprintf('%12s', cats{:}); fprintf('\n');
for w = 1:numel(win)
    fprintf('%-13s', win(w).name);
    for k = 1:numel(cats)
        fprintf('%12.3f', mean(R.dwell(:,w,k), 'omitnan'));
    end
    fprintf('\n');
end

% -- check 1: items vs empty during encoding
enc = strcmp({win.name}, 'encoding');
onItem  = sum(mean(R.dwell(:,enc,[1 2 3 4]), 1, 'omitnan'));
onEmpty = mean(R.dwell(:,enc,5), 'omitnan');
fprintf('\n[check 1] encoding: %.3f of time on occupied vertices vs %.3f on empty ones\n', ...
    onItem, onEmpty);
verdict(onItem > 2*onEmpty, 'gaze prefers occupied vertices during encoding');

% -- check 2: does drift correction help?
Ru = evalc_quiet(@() stage4_measures(subj, struct('driftCorrect', false, 'save', false)));
ci = find(strcmp(cats, 'centre'));
for wn = {'cue1','cue2'}
    w = find(strcmp({win.name}, wn{1}));
    a = mean(Ru.dwell(:,w,ci), 'omitnan');
    b = mean(R.dwell(:,w,ci), 'omitnan');
    fprintf('[check 2] %-5s centre dwell  raw %.3f -> corrected %.3f  (%+.1f%%)\n', ...
        wn{1}, a, b, 100*(b-a)/max(a,eps));
end

% -- check 3: pupil light reflex
t = R.pupilT; p = mean(R.pupil, 1, 'omitnan');
w1 = t >= 0 & t < 200; w2 = t >= 700 & t < 1200;
fprintf('[check 3] pupil 0-200 ms after encoding onset %+.1f, 700-1200 ms %+.1f (a.u., area)\n', ...
    mean(p(w1),'omitnan'), mean(p(w2),'omitnan'));
verdict(mean(p(w2),'omitnan') < mean(p(w1),'omitnan'), ...
    'pupil constricts after the dots appear (light reflex present)');

% -- entry times to the probed AOI
w = find(strcmp({win.name}, 'cueInterval'));
e = R.entryProbedMs(:,w);
fprintf('\n[cue interval] first fixation reaches the probed AOI on %d/%d trials, median %.0f ms\n', ...
    sum(~isnan(e)), numel(e), median(e,'omitnan'));
fprintf('[cue interval] mean fixations per 800 ms window: %.2f\n', ...
    mean(R.nFixWin(:,w),'omitnan'));
end

function out = evalc_quiet(fn)
[~, out] = evalc('fn()');
end

function verdict(tf, msg)
if tf, fprintf('          OK   %s\n', msg);
else,  fprintf('        FAIL   %s\n', msg); end
end
