function R = stage4_measures(subj, opt)
% STAGE 4  Gaze and pupil measures per trial, plus the across-trial
%          proportion-over-time matrices the hypothesis is actually tested on.
%
% Drift correction
%   The session carries a systematic gaze offset (see diag_drift) larger than
%   one AOI radius, and the experiment runs no drift correction. Every trial is
%   therefore corrected by the median gaze during the preceding ITI baselines,
%   where the fixation circle is on screen and the participant has an explicit
%   target. A running median over the last `driftWin` ITIs is used so a single
%   bad ITI cannot move a trial.
%
% AOI categories, relative to each trial
%   probed        the last cued vertex (the colour that gets probed)
%   cue1          the first cued vertex (== probed on one-cue trials)
%   chunkMate     other vertices of the SAME learned chunk as the cued item
%   otherItem     remaining occupied vertices
%   emptyVertex   hexagon vertices holding no item on this trial
%   centre        within centreRadiusDeg of the hexagon centre
%   elsewhere     everything else on screen
%
% "Looking at nothing" lives in `chunkMate` and `emptyVertex`: the display is
% blank from retention onward, so any structure there is memory-driven.

if nargin < 1, subj = '88'; end
if nargin < 2, opt = struct(); end
opt = setdefaults(opt, struct( ...
    'aoiRadiusDeg',   1.5, ...   % ANALYSIS_PLAN section 4
    'centreRadiusDeg',1.5, ...
    'driftWin',       5,   ...   % ITIs contributing to the running drift estimate
    'driftCorrect',   true, ...
    'binMs',          20,  ...   % proportion-over-time resolution
    'baselineMs',     [-200 0], ...  % pupil baseline, relative to encoding onset
    'minValidPct',    70, ...    % trial rejection threshold
    'save',           true));    % off when called for a comparison run

P = paths_r0013(subj);
fprintf('=== STAGE 4: measures, subject %s ===\n', P.subj);
S = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)));
T = S.T; g = T.geom; tr = T.main;
g.aoiRadiusPx = opt.aoiRadiusDeg * g.pxPerDeg;
n = numel(tr);

% ------------------------------------------------------- drift estimation
[offs, offUsed] = estimateDrift(tr, g, opt);
R.drift = struct('perTrial', offs, 'applied', offUsed, 'opt', opt);
fprintf('  drift correction %s (median applied shift %.2f deg)\n', ...
    ternary(opt.driftCorrect,'ON','OFF'), ...
    median(hypot(offUsed(:,1), offUsed(:,2)))/g.pxPerDeg);

% --------------------------------------------------------- per-trial loop
% Window durations come from the session's own saved p.durations, not from
% constants here. retentionDuration and cueIntervalDuration changed from 0.8 to
% 1.4 s on 2026-08-17, so a hardcoded 800 ms would silently truncate every new
% session's two most important windows and quietly pad sbj_88's.
win = windowSpec(T.cfg.p);
fprintf('  windows (ms): %s\n', strjoin(arrayfun(@(w) ...
    sprintf('%s %g', w.name, w.dur), win, 'UniformOutput', false), ', '));
cats = {'probed','cue1','chunkMate','otherItem','emptyVertex','centre','elsewhere'};
nW = numel(win); nC = numel(cats);

R.dwell   = nan(n, nW, nC);     % proportion of valid time in each category
R.nFixWin = nan(n, nW);
R.firstFixCat = nan(n, nW);     % index into cats of the first fixation
R.entryProbedMs = nan(n, nW);   % time from window onset to first probed-AOI fixation
R.saccAmpDeg  = nan(n, nW);
R.saccRateHz  = nan(n, nW);
R.pupilBase   = nan(n,1);

meta = table();
meta.trial = [tr.trial]'; meta.block = [tr.block]';
meta.cell  = categorical({tr.cell}');
meta.encodingType = [tr.encodingType]';
meta.cueCount     = [tr.cueCount]';
meta.transitionType = [tr.transitionType]';
meta.probedIsChunk  = [tr.probedIsChunk]';
meta.correct  = [tr.correct]';
meta.rt       = [tr.rt]';
meta.absErrDeg = [tr.absErrDeg]';
meta.hueErrorDeg = [tr.hueErrorDeg]';
meta.lumEncoding = [tr.lumEncoding]';
meta.lumDelta    = [tr.lumDelta]';
meta.pctValid = T.qual.pctValid;
meta.include  = T.qual.pctValid >= opt.minValidPct;

% proportion-over-time, one matrix per window: trials x bins x categories
POT = cell(nW,1);
for w = 1:nW, POT{w} = nan(n, ceil(win(w).dur/opt.binMs), nC); end

% pupil time course, aligned to encoding onset, spanning the whole trial core
tAxis = (-500 : opt.binMs : 4600)';       % ms relative to encoding onset
R.pupilT = tAxis;
R.pupil  = nan(n, numel(tAxis));

for i = 1:n
    a = tr(i);
    dx = offUsed(i,1); dy = offUsed(i,2);
    x = a.x - dx; y = a.y - dy;

    aoi = classify(x, y, a, g, opt);          % per-sample category index
    fixCat = classifyFix(a, dx, dy, g, opt);  % per-fixation category index

    for w = 1:nW
        t0 = a.ev.(win(w).anchor);
        if isnan(t0), continue; end
        sel = a.t >= t0 & a.t < t0 + win(w).dur & a.valid;
        if ~any(sel), continue; end
        c = aoi(sel);
        for k = 1:nC, R.dwell(i,w,k) = mean(c == k); end

        % proportion over time
        rel = a.t(sel) - t0;
        b = floor(rel / opt.binMs) + 1;
        nb = size(POT{w},2);
        keep = b >= 1 & b <= nb;
        for k = 1:nC
            POT{w}(i,:,k) = accumarray(b(keep), c(keep)==k, [nb 1], @mean, NaN);
        end

        % fixation-based measures in this window
        fs = a.fix.tstart >= t0 & a.fix.tstart < t0 + win(w).dur;
        R.nFixWin(i,w) = sum(fs);
        if any(fs)
            fc = fixCat(fs);
            R.firstFixCat(i,w) = fc(1);
            hit = find(fc == 1, 1);            % 1 == 'probed'
            if ~isempty(hit)
                ft = a.fix.tstart(fs);
                R.entryProbedMs(i,w) = ft(hit) - t0;
            end
        end
        ss = a.sacc.tstart >= t0 & a.sacc.tstart < t0 + win(w).dur;
        if any(ss)
            R.saccAmpDeg(i,w) = mean(a.sacc.ampDeg(ss), 'omitnan');
        end
        R.saccRateHz(i,w) = sum(ss) / (win(w).dur/1000);
    end

    % ---- pupil, baseline-corrected to the pre-encoding fixation
    tEnc = a.ev.encoding;
    if ~isnan(tEnc)
        rel = a.t - tEnc;
        bsel = rel >= opt.baselineMs(1) & rel < opt.baselineMs(2) & ~isnan(a.p);
        if sum(bsel) >= 10
            base = median(a.p(bsel));
            R.pupilBase(i) = base;
            pd = a.p - base;
            R.pupil(i,:) = binMean(rel, pd, tAxis, opt.binMs);
        end
    end
end

R.cats = cats; R.win = win; R.meta = meta; R.POT = POT; R.geom = g;
R.opt = opt;

fprintf('  %d trials, %d included at >=%.0f%% valid samples\n', ...
    n, sum(meta.include), opt.minValidPct);
fprintf('  pupil baseline recovered on %d trials\n', sum(~isnan(R.pupilBase)));

if opt.save
    save(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj)), 'R', '-v7.3');
    fprintf('  saved measures_sbj%s.mat\n', P.subj);
end
end

% =======================================================================
function w = windowSpec(p)
% Anchors are field names in tr.ev; durations come from the session's own
% p.durations so the windows always match what was actually presented.
% The response window has no fixed duration - 1500 ms is an analysis choice,
% covering the bulk of a ~2.5 s median RT without running into the feedback.
d = struct('encoding',2, 'retention',0.8, 'firstCue',0.15, 'cueInterval',0.8, ...
           'secondCue',0.15);
if nargin >= 1 && isstruct(p) && isfield(p, 'durations')
    f = fieldnames(d);
    for i = 1:numel(f)
        if isfield(p.durations, f{i}), d.(f{i}) = p.durations.(f{i}); end
    end
end
w = struct('name', {'encoding','retention','cue1','cueInterval','cue2','response'}, ...
           'anchor', {'encoding','retention','cue1','cueInt','cue2','response'}, ...
           'dur',    {d.encoding*1000, d.retention*1000, d.firstCue*1000, ...
                      d.cueInterval*1000, d.secondCue*1000, 1500});
end

function [offs, used] = estimateDrift(tr, g, opt)
% Per-trial offset of reported gaze from the fixation circle during the ITI.
n = numel(tr);
offs = nan(n,2);
for i = 1:n
    a = tr(i);
    if isnan(a.ev.baseline), continue; end
    s = a.t >= a.ev.baseline & a.t <= a.ev.trialEnd & a.valid;
    if sum(s) < 20, continue; end
    d = hypot(a.x(s) - g.center(1), a.y(s) - g.center(2));
    keep = d < 4 * g.pxPerDeg;      % ignore ITIs where they looked away entirely
    if sum(keep) < 20, continue; end
    xs = a.x(s); ys = a.y(s);
    offs(i,:) = [median(xs(keep)) - g.center(1), median(ys(keep)) - g.center(2)];
end
% Trial i is corrected by the running median of the ITIs BEFORE it. Trial 1
% has no preceding ITI, so it borrows the first available estimate.
used = zeros(n,2);
if ~opt.driftCorrect, return; end
blk = [tr.block];
for i = 1:n
    % Running median of the ITIs BEFORE this trial, from the SAME block only.
    %
    % It used to run over trial index alone, which walks across block
    % boundaries. That is wrong whenever the offset can jump between blocks -
    % and it can, because each block is recalibrated, and a tracker-side drift
    % correction (when one runs) may apply its own offset at block start. Mixing
    % the two sides of a boundary mis-corrects the first few trials of a block.
    sameBlock = find(blk == blk(i));
    prior = sameBlock(sameBlock < i);
    prior = prior(max(1, end - opt.driftWin + 1) : end);
    v = offs(prior, :);
    v = v(~isnan(v(:,1)), :);
    if isempty(v)
        % First trials of a block: fall back to the earliest usable ITIs from
        % this block rather than the previous one.
        later = sameBlock(sameBlock > i);
        v = offs(later, :);
        v = v(~isnan(v(:,1)), :);
        if isempty(v), continue; end
        v = v(1:min(opt.driftWin, size(v,1)), :);
    end
    used(i,:) = median(v, 1);
end
end

function c = classify(x, y, a, g, opt)
% Per-sample AOI category index. Order of the tests is the priority order.
n = numel(x);
c = zeros(n,1);                      % 0 = invalid/NaN
rA = opt.aoiRadiusDeg * g.pxPerDeg;
rC = opt.centreRadiusDeg * g.pxPerDeg;

items  = a.itemVertices(:)';
probed = a.probedVertex;
cue1   = a.firstCueVertex;
mates  = chunkMates(a, g);
empt   = setdiff(1:6, items);

near = @(v) hypot(x - g.vertex(v,1), y - g.vertex(v,2)) <= rA;

inProbed = false(n,1); if ~isnan(probed), inProbed = near(probed); end
inCue1   = false(n,1); if ~isnan(cue1) && cue1 ~= probed, inCue1 = near(cue1); end
inMate   = false(n,1); for v = mates, inMate = inMate | near(v); end
inOther  = false(n,1);
for v = setdiff(items, [probed cue1 mates]), inOther = inOther | near(v); end
inEmpty  = false(n,1); for v = empt, inEmpty = inEmpty | near(v); end
inCentre = hypot(x - g.center(1), y - g.center(2)) <= rC;

c(:) = 7;                                    % elsewhere
c(inCentre) = 6;
c(inEmpty)  = 5;
c(inOther)  = 4;
c(inMate)   = 3;
c(inCue1)   = 2;
c(inProbed) = 1;
c(isnan(x) | isnan(y)) = 0;
end

function fc = classifyFix(a, dx, dy, g, opt)
fx = a.fix.x - dx; fy = a.fix.y - dy;
fc = classify(fx, fy, a, g, opt);
end

function m = chunkMates(a, g)
% Vertices of the same learned chunk as the probed item, excluding the probed
% one. Empty when the probed item is a non-chunk colour.
m = [];
if isnan(a.probedVertex) || a.probedIsChunk ~= 1, return; end
for k = 1:size(g.chunkCorners,1)
    if any(g.chunkCorners(k,:) == a.probedVertex)
        m = setdiff(g.chunkCorners(k,:), a.probedVertex);
        % only count mates that actually carried an item this trial
        m = intersect(m, a.itemVertices(:)');
        return
    end
end
end

function y = binMean(t, v, tAxis, binMs)
y = nan(1, numel(tAxis));
ok = ~isnan(v);
if ~any(ok), return; end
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

function v = ternary(c, a, b)
if c, v = a; else, v = b; end
end
