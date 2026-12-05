function diag_hue_mapping(subj)
% Decisive test of the continuous-wheel scoring.
%
% The wheel reports a hue angle. The trial is scored against
% targetHueDeg = paletteHues(TargetPoolIdx). That is only correct if pool
% index i really is the colour at paletteHues(i). This measures the true
% CIE L*C*h hue of the RGB that was actually drawn on each trial and compares
% it with the hue the experiment scored against.
%
% If they disagree, every hue error is computed against the wrong reference
% and performance is forced to chance no matter what the participant does.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
S = load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))); B = S.B;
CA = B.cfg.ColorAssignment;

fprintf('\n--- pool colours vs the hue labels used for scoring ---\n');
fprintf('  palette: %s, L*=%g, C*=%g\n', CA.paletteName, CA.paletteLstar, CA.paletteCstar);
fprintf('  idx   labelled hue   true hue of ColorPool row   difference\n');
d = nan(12,1);
for i = 1:12
    trueHue = srgbToLabHue(CA.ColorPool(i,:));
    lab = CA.paletteHues(i);
    d(i) = mod(trueHue - lab + 180, 360) - 180;
    fprintf('  %3d   %10.1f     %14.1f            %+8.1f\n', i, lab, trueHue, d(i));
end
fprintf('  max |difference| = %.1f deg\n', max(abs(d)));
if max(abs(d)) < 5
    fprintf('  => pool ordering matches the hue labels. Scoring reference is correct.\n');
else
    fprintf('  => MISMATCH: ColorPool row i is NOT the colour at paletteHues(i).\n');
end

% Now the per-trial check, which also catches a wrong TargetPoolIdx.
c = load(fullfile(P.dataDir, sprintf('sbj_%sColorMeta.mat', P.subj)));
DC = c.data_Colors;
M = B.main;
n = height(M);
dTrial = nan(n,1);
for i = 1:n
    s = DC{M.block(i), M.trial(i)};
    if isempty(s) || ~isfield(s,'TargetColor'), continue; end
    dTrial(i) = mod(srgbToLabHue(s.TargetColor) - M.targetHueDeg(i) + 180, 360) - 180;
end
fprintf('\n--- per trial: true hue of the drawn target colour vs targetHueDeg ---\n');
fprintf('  median |difference| %.1f deg, max %.1f deg, n=%d\n', ...
    median(abs(dTrial),'omitnan'), max(abs(dTrial)), sum(~isnan(dTrial)));

% And the other half: is the item that was probed the item at the cued vertex?
bad = 0;
for i = 1:n
    s = DC{M.block(i), M.trial(i)};
    if isempty(s), continue; end
    j = find(s.ItemVertices(:)' == M.probedVertex(i), 1);
    if isempty(j) || s.ItemPoolIdx(j) ~= M.targetColorIdx(i), bad = bad + 1; end
end
fprintf('  trials where the probed colour is NOT the item at the cued vertex: %d / %d\n', bad, n);

% Re-score with the true hue and see whether performance changes.
trueTarget = nan(n,1);
for i = 1:n
    s = DC{M.block(i), M.trial(i)};
    if ~isempty(s) && isfield(s,'TargetColor')
        trueTarget(i) = srgbToLabHue(s.TargetColor);
    end
end
reErr = mod(M.respHueDeg - trueTarget + 180, 360) - 180;
fprintf('\n--- rescoring against the true drawn hue ---\n');
fprintf('  as scored:  hit %.3f, mean |err| %.1f deg\n', ...
    mean(M.correct), mean(abs(M.hueErrorDeg),'omitnan'));
fprintf('  rescored:   hit %.3f, mean |err| %.1f deg\n', ...
    mean(abs(reErr) <= 30), mean(abs(reErr),'omitnan'));

% Swap errors: did the response match a NON-probed item shown on that trial?
nearOther = 0; nearTarget = 0;
for i = 1:n
    s = DC{M.block(i), M.trial(i)};
    if isempty(s), continue; end
    hues = arrayfun(@(k) CA.paletteHues(s.ItemPoolIdx(k)), 1:numel(s.ItemPoolIdx));
    dd = abs(mod(M.respHueDeg(i) - hues + 180, 360) - 180);
    [~, closest] = min(dd);
    if dd(closest) <= 30
        if s.ItemVertices(closest) == M.probedVertex(i), nearTarget = nearTarget + 1;
        else, nearOther = nearOther + 1; end
    end
end
fprintf('\n--- swap analysis (response within 30 deg of some shown item) ---\n');
fprintf('  matched the probed item %d, matched a different shown item %d, matched none %d\n', ...
    nearTarget, nearOther, n - nearTarget - nearOther);
end

function h = srgbToLabHue(rgb)
% sRGB (0-1) -> CIE L*a*b* hue angle in degrees.
rgb = rgb(:)';
lin = (rgb <= 0.04045) .* (rgb/12.92) + (rgb > 0.04045) .* (((rgb+0.055)/1.055).^2.4);
M = [0.4124564 0.3575761 0.1804375; ...
     0.2126729 0.7151522 0.0721750; ...
     0.0193339 0.1191920 0.9503041];
xyz = (M * lin')';
white = [0.95047, 1.00000, 1.08883];
t = xyz ./ white;
f = (t > 0.008856) .* (t.^(1/3)) + (t <= 0.008856) .* (7.787*t + 16/116);
a = 500*(f(1) - f(2));
b = 200*(f(2) - f(3));
h = mod(atan2d(b, a), 360);
end
