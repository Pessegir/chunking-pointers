function LC = stage7_lumcontrol(subj, opt)
%STAGE 7  Pupillary light reflex from the control block, and its subtraction.
%
% The control block replays the SAME displays with no memory demand and no
% response (runLuminanceControl reuses encoding_main verbatim, cues included).
% Its pupil trace is therefore the light reflex alone. Subtracting it from the
% main-phase trace, condition by condition, leaves the cognitive component.
%
% Kept as a SEPARATE stage on purpose. Nothing upstream changes, stage4's raw
% traces stay exactly as they were, and the corrected traces are produced
% alongside them - so "with" and "without" can be compared rather than the
% correction being applied invisibly.
%
% WHERE THE SUBTRACTION IS VALID. A control trial is identical to a main trial
% from encoding onset until the second cue ends; after that a main trial shows
% the response wheel and a control trial a fixation hold. So the two are only
% comparable over
%       0 .. encoding + retention + cue1 + cueInterval + cue2
% which is about 4.5 s at the current durations. Beyond that the subtraction is
% meaningless and this stage refuses to do it.
%
% WHAT IT GROUPS BY, AND WHY THAT CHANGED (2026-08-21). The first version
% estimated a reflex per encodingType - 6 mixed / 3 chunk / 3 non-chunk. On
% sbj_51 that gave split-half r = 0.30 / 0.01 / -0.01, and the logged covariate
% explains why: display luminance came out 0.3405 / 0.3396 / 0.3396, a range of
% 0.24%. The isoluminant palette had already equated the three, so the block was
% estimating noise, and Spearman-Brown put the trials needed for r = 0.7 at ~91
% and ~1584. More trials of the same thing was never going to fix it.
%
% The one contrast that DOES differ physically is set size: six coloured discs
% against three coloured discs plus three grey placeholders, and the placeholder
% grey is not isoluminant with the palette. The control block now samples that
% contrast only, half its trials each, and this stage groups by it.
%
% AND WHAT IT IS FOR. Because 3-vs-6 is also the main phase's headline pupil
% contrast, a control estimate this block produces is not a nuisance term to
% subtract - it is the MANIPULATION CHECK on that contrast. If passive viewing
% of the same displays reproduces the main-phase difference, that difference is
% light, not memory load. If it does not, the main-phase effect survives. The
% subtraction is still computed and reported, but the check is the headline.
%
% IS IT RELIABLE ENOUGH TO SUBTRACT? Subtracting a noisy estimate ADDS variance
% rather than removing bias, so this stage measures it directly: it splits the
% control trials in half, computes the per-group trace on each half
% independently, and correlates them. A subtraction whose split-half reliability
% is low should not be applied - the number is reported and the decision is left
% to you rather than being silently made here.

if nargin < 1, subj = '88'; end
if nargin < 2, opt = struct(); end
opt = setdefaults(opt, struct( ...
    'groupBy',     'setSize', ...       % 'setSize' (6 vs 3, the only real luminance
                                    ...  % difference) or 'encodingType' (the old
                                    ...  % three-way split, kept for comparison)
    'minTrials',   8,   ...             % per group, below which the estimate is refused
    'minSplitR',   0.6, ...             % split-half r below which subtraction is discouraged
    'nSplits',     200));               % random splits for the reliability estimate

P = paths_r0013(subj);
fprintf('=== STAGE 7: luminance control, subject %s ===\n', P.subj);

lcFile = fullfile(P.dataDir, sprintf('sbj_%s_lumControl.mat', P.subj));
if ~isfile(lcFile)
    fprintf(['  No control block for this subject (%s).\n' ...
             '  runLuminanceControl executes after the main blocks; a session that\n' ...
             '  ended early never reached it. Nothing to subtract - the raw pupil\n' ...
             '  traces from stage4 stand on their own.\n'], lcFile);
    LC = struct('available', false);
    return
end

S = load(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj))); R = S.R;
Tb = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj))); T = Tb.T;
C = load(lcFile);

% ---- the control trials, from the same EDF -----------------------------
load(P.matMain, 'edf');
seg = controlSegments(edf);
fprintf('  %d control trials found in the EDF\n', numel(seg));
if numel(seg) < 2*opt.minTrials
    fprintf('  Too few to estimate a reflex. Stopping.\n');
    LC = struct('available', false); return
end

% Condition per control trial, from the record runLuminanceControl saved
dl = C.data_lumControl;
etype = nan(numel(seg),1);
for i = 1:min(numel(seg), numel(dl))
    if ~isempty(dl{i}) && isfield(dl{i}, 'EncodingType')
        etype(i) = dl{i}.EncodingType;
    end
end

% ---- pupil trace per control trial, same recipe as stage4 --------------
tAxis = R.pupilT;
valid = tAxis <= validUntilMs(T.cfg.p);
pupC = nan(numel(seg), numel(tAxis));
for i = 1:numel(seg)
    tr = buildControlTrial(edf, seg(i), T.geom);
    if isnan(tr.tEncoding), continue; end
    rel = tr.t - tr.tEncoding;
    b = rel >= R.opt.baselineMs(1) & rel < R.opt.baselineMs(2) & ~isnan(tr.p);
    if sum(b) < 10, continue; end
    pupC(i,:) = binMean(rel, tr.p - median(tr.p(b)), tAxis, R.opt.binMs);
end
got = ~all(isnan(pupC), 2);
fprintf('  pupil recovered on %d of them\n', sum(got));
fprintf('  subtraction valid over 0 to %.0f ms (to the end of the second cue)\n', ...
    validUntilMs(T.cfg.p));

% ---- reflex per group, and how reliable it is --------------------------
% Collapsing to set size roughly doubles the trials behind each estimate as well
% as targeting the contrast that exists, so it helps the reliability twice over.
if strcmp(opt.groupBy, 'setSize')
    toGrp   = @(e) 1 + (e ~= 1);        % 1 = six colours, 2 = three + placeholders
    etype   = toGrp(etype);
    grpMain = toGrp(R.meta.encodingType);
else
    grpMain = R.meta.encodingType;
end
groups = unique(etype(~isnan(etype)))';
LC.groups = groups; LC.t = tAxis; LC.validMask = valid;
LC.reflex = nan(numel(groups), numel(tAxis));
LC.n = zeros(numel(groups),1);
LC.splitR = nan(numel(groups),1);

fprintf('\n  %-14s %5s %10s %14s\n', 'group', 'n', 'split-half r', 'peak reflex');
for gi = 1:numel(groups)
    k = find(etype == groups(gi) & got);
    LC.n(gi) = numel(k);
    if numel(k) < opt.minTrials
        fprintf('  %-14s %5d   too few, refused\n', groupName(groups(gi), opt.groupBy), numel(k));
        continue
    end
    LC.reflex(gi,:) = mean(pupC(k,:), 1, 'omitnan');

    % Split-half reliability of THIS group's reflex estimate, over the valid
    % window only, averaged across random splits.
    r = nan(opt.nSplits,1);
    for s2 = 1:opt.nSplits
        p2 = k(randperm(numel(k)));
        h1 = mean(pupC(p2(1:floor(end/2)), valid), 1, 'omitnan');
        h2 = mean(pupC(p2(floor(end/2)+1:end), valid), 1, 'omitnan');
        ok = ~isnan(h1) & ~isnan(h2);
        if sum(ok) > 10, r(s2) = corr(h1(ok)', h2(ok)'); end
    end
    LC.splitR(gi) = median(r, 'omitnan');
    pk = LC.reflex(gi, valid);
    fprintf('  %-14s %5d %10.2f %11.1f a.u.\n', groupName(groups(gi), opt.groupBy), ...
        numel(k), LC.splitR(gi), pk(find(abs(pk) == max(abs(pk)), 1)));
end

% ---- corrected main-phase traces ---------------------------------------
LC.pupilRaw = R.pupil;
LC.pupilCorrected = R.pupil;
LC.corrected = false(size(R.pupil,1),1);
for gi = 1:numel(groups)
    if isnan(LC.splitR(gi)) || all(isnan(LC.reflex(gi,:))), continue; end
    k = grpMain == groups(gi);
    LC.pupilCorrected(k, valid) = R.pupil(k, valid) - LC.reflex(gi, valid);
    LC.pupilCorrected(k, ~valid) = NaN;      % refuse beyond the comparable window
    LC.corrected(k) = true;
end

LC.available = true; LC.opt = opt;
LC.reliable = all(LC.splitR(~isnan(LC.splitR)) >= opt.minSplitR);

fprintf('\n  %d of %d main trials corrected\n', sum(LC.corrected), size(R.pupil,1));
if LC.reliable
    fprintf('  Split-half reliability is above %.2f for every group - the estimate is\n', opt.minSplitR);
    fprintf('  stable enough that subtracting it removes more bias than it adds noise.\n');
else
    fprintf('  *** At least one group falls below the %.2f reliability floor.\n', opt.minSplitR);
    fprintf('  Subtracting an unreliable reflex estimate ADDS variance. Prefer the raw\n');
    fprintf('  traces, or pool groups, or collect more control trials.\n');
end

% ---- what the correction actually changed -------------------------------
fprintf('\n  === MANIPULATION CHECK: is the 3-vs-6 pupil effect light or load? ===\n');
segw = tAxis >= 2000 & tAxis < 2800 & valid;     % retention window

% Passive viewing, no memory demand: whatever difference survives HERE is light.
if numel(groups) >= 2
    c6 = mean(LC.reflex(1, segw), 'omitnan');
    c3 = mean(LC.reflex(2, segw), 'omitnan');
    LC.checkPassiveDiff = c6 - c3;
    fprintf('    passive  6 %+6.1f | 3 %+6.1f | difference %+6.1f a.u.\n', c6, c3, c6 - c3);
else
    LC.checkPassiveDiff = NaN;
    fprintf('    only one group recovered - no passive contrast available\n');
end

for src = {'pupilRaw','pupilCorrected'}
    v = LC.(src{1});
    a = mean(mean(v(grpMain == 1, segw), 2, 'omitnan'), 'omitnan');
    b = mean(mean(v(grpMain ~= 1, segw), 2, 'omitnan'), 'omitnan');
    fprintf('    %-16s 6 %+6.1f | 3 %+6.1f | difference %+6.1f a.u.\n', ...
        src{1}, a, b, a - b);
    if strcmp(src{1}, 'pupilRaw'), LC.checkMainDiff = a - b; end
end

fprintf('\n    READ IT THIS WAY:\n');
if ~isnan(LC.checkPassiveDiff) && abs(LC.checkMainDiff) > eps
    ratio = LC.checkPassiveDiff / LC.checkMainDiff;
    fprintf('      passive difference is %.0f%% of the main-phase difference.\n', 100*ratio);
    if abs(ratio) < 0.25
        fprintf('      Small. Take the memory demand away and the difference largely\n');
        fprintf('      goes with it, so the main-phase 3-vs-6 effect is load, not light.\n');
    else
        fprintf('      Large. A substantial part of the main-phase 3-vs-6 effect is\n');
        fprintf('      present with no memory demand, so report the corrected trace.\n');
    end
end
fprintf('      This block cannot speak to chunk-vs-non-chunk - those two are\n');
fprintf('      isoluminant by construction and it no longer samples them separately.\n');

save(fullfile(P.resDir, sprintf('lumcontrol_sbj%s.mat', P.subj)), 'LC');
fprintf('  saved lumcontrol_sbj%s.mat\n', P.subj);
end

% =======================================================================
function ms = validUntilMs(p)
d = p.durations;
ms = 1000 * (d.encoding + d.retention + d.firstCue + d.cueInterval + d.secondCue);
end

function s = groupName(e, mode)
if nargin > 1 && strcmp(mode, 'setSize')
    n = {'6 colours','3 + placeholders'};
    s = n{max(1,min(2,e))};
else
    n = {'6 mixed','3 chunk','3 non-chunk'};
    s = n{max(1,min(3,e))};
end
end

function seg = controlSegments(edf)
txt = edf.msg.text; tm = edf.msg.time;
iS = find(startsWith(txt,'TRIAL_START'));
iL = find(startsWith(txt,'LUMCONTROL 1'));
iE = find(startsWith(txt,'TRIAL_END'));
seg = struct('i0',{},'i1',{},'t0',{},'t1',{});
for k = 1:numel(iS)
    % a control trial is a TRIAL_START immediately preceded by LUMCONTROL 1
    if ~any(abs(iL - iS(k)) <= 2), continue; end
    b = iE(find(iE > iS(k), 1));
    if isempty(b), continue; end
    seg(end+1) = struct('i0',iS(k),'i1',b,'t0',tm(iS(k)),'t1',tm(b)); %#ok<AGROW>
end
end

function tr = buildControlTrial(edf, s, ~)
txt = edf.msg.text(s.i0:s.i1); tm = edf.msg.time(s.i0:s.i1);
i = find(startsWith(txt, 'ENCODING_ONSET'), 1);
tr.tEncoding = NaN; if ~isempty(i), tr.tEncoding = tm(i); end
sel = edf.samp.t >= s.t0 & edf.samp.t <= s.t1;
tr.t = edf.samp.t(sel);
pL = edf.samp.pL(sel); pR = edf.samp.pR(sel);
pL(pL <= 0) = NaN; pR(pR <= 0) = NaN;
tr.p = mean([pL pR], 2, 'omitnan');
tr.p(all(isnan([pL pR]),2)) = NaN;
end

function y = binMean(t, v, tAxis, binMs)
y = nan(1, numel(tAxis));
ok = ~isnan(v); if ~any(ok), return; end
t = t(ok); v = v(ok);
b = round((t - tAxis(1)) / binMs) + 1;
keep = b >= 1 & b <= numel(tAxis);
y = accumarray(b(keep), v(keep), [numel(tAxis) 1], @mean, NaN)';
end

function o = setdefaults(o, d)
f = fieldnames(d);
for i = 1:numel(f)
    if ~isfield(o, f{i}), o.(f{i}) = d.(f{i}); end
end
end
