function E = group_eye(subj, opt)
%GROUP_EYE  Per-trial eye measures on a common timeline and spatial frame, so
%           participants can be pooled and conditions split.
%
%   E = group_eye('61')          % writes results/group_eye_sbj61.mat
%
% Needs stage 2-4 outputs (behaviour, trials, measures) for the subject.
%
% WHY THIS IS NOT JUST stage4 + stage5 AGAIN
%
% 1. The reference item changes over the trial. stage4/stage5 score every
%    window against the PROBED item, which is fine for a one-participant
%    readout but wrong for a condition split: during the cue interval of a
%    two-cue trial the participant has not seen the second cue, so gaze there
%    can only be about the FIRST cued item. Here:
%        fixation .. cue interval   -> scored against the first cued item
%        cue 2 (or its blank slot), response -> scored against the probed item
%    Pre-cue epochs are scored against the item that WILL be cued, which the
%    participant cannot know, so they double as a chance baseline.
%
% 2. Categories come from the cued item's TRIPLET. Both vertex triplets are the
%    same shape (mirror images), so "set-mates" is the same spatial relation
%    whether the cued triplet was a learned chunk or the independent set. That
%    gives the primary test a geometry-matched baseline, which stage4's
%    chunkMate category (empty whenever the probed item is independent) lacks.
%
% 3. One timeline. Each epoch is aligned to its OWN marker and placed at its
%    nominal offset from encoding onset, so marker jitter and the known +33 ms
%    pre-encoding flip delay never smear an epoch boundary.
%
% 4. Rig-independent events. Saccades and microsaccades are re-detected from
%    raw samples (Engbert & Kliegl, velocity threshold in degrees via the
%    session's own screenCal) for every participant. The EyeLink online
%    parser's thresholds depend on the Host PC's physical.ini, which was wrong
%    on the rig sbj_62 ran on. Events near blinks are dropped (lid artefacts).
%
% 5. Pupil uses the primary eye only (averaging eyes creates steps whenever one
%    drops out), removes blink edges, and is expressed as % change from the
%    pre-encoding baseline so participants on different cameras can be pooled.

if nargin < 1, subj = '62'; end
if nargin < 2, opt = struct(); end
opt = setdefaults(opt, struct( ...
    'binMs',       25,   ...   % every epoch boundary is a multiple of 25 ms
    'aoiDeg',      1.5,  ...   % ANALYSIS_PLAN section 3
    'centreDeg',   1.5,  ...
    'respMs',      1500, ...   % response epoch analysed, as in stage4
    'maxEccDeg',   8,    ...   % gaze-bias samples beyond this are off-display
    'heatEpochs',  {{'encoding','retention','cueInterval','response'}}, ...
    'heatLimDeg',  8,    ...
    'heatBinDeg',  0.2,  ...
    'lambda',      6,    ...   % Engbert & Kliegl velocity threshold
    'minDurMs',    6,    ...
    'minIsiMs',    20,   ...
    'minAmpDeg',   0.03, ...
    'microMaxDeg', 1,    ...
    'blinkPadMs',  100,  ...   % pupil: blink edges removed
    'gazeBlinkPadMs', 50, ...  % gaze: lid artefacts at blink edges removed
    'pupilMaxRelSpeed', 0.005, ... % per ms; see the pupil block
    'baseMs',      [-200 0], ...
    'pupilMaxGapMs', 1000, ... % gaps up to this long are linearly interpolated
    'minBaseSamp', 50));

P = paths_r0013(subj);
fprintf('=== GROUP EYE: subject %s ===\n', P.subj);
S = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)), 'T');   T = S.T;
S = load(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj)), 'R'); R = S.R;
S = load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj)), 'B'); B = S.B;
clear S
tr = T.main; g = T.geom; n = numel(tr);
assert(isequal([tr.trial]', R.meta.trial), 'group_eye:order', ...
    'trials and measures files are not in the same trial order');
fs = T.hdr.sampleRate;
ppd = g.pxPerDeg;

% ------------------------------------------------------------ timeline
d = T.cfg.p.durations;
ep.name  = {'fixation','encoding','retention','cue1','cueInterval','cue2','response'};
ep.label = {'Fixation','Encoding','Retention','Cue 1','Cue interval','Cue 2','Response'};
ep.dur   = round(1000*[d.preEncoding d.encoding d.retention d.firstCue ...
                       d.cueInterval d.secondCue]);
ep.dur(end+1) = opt.respMs;
ep.start = [-ep.dur(1), 0, cumsum(ep.dur(2:end-1))];
ep.ref   = [1 1 1 1 1 2 2];              % 1 = first cued item, 2 = probed item
assert(all(mod(ep.start, opt.binMs) == 0), 'group_eye:bins', ...
    'epoch starts %s are not multiples of the %d ms bin', mat2str(ep.start), opt.binMs);
edges = ep.start(1) : opt.binMs : ep.start(end) + ep.dur(end);
nb = numel(edges) - 1;
tBin = edges(1:end-1) + opt.binMs/2;
binEpoch = arrayfun(@(t) find(t >= ep.start, 1, 'last'), tBin);

% ------------------------------------------------------------ geometry, degrees
Vd = [(g.vertex(:,1) - g.center(1)), -(g.vertex(:,2) - g.center(2))] / ppd;  % y up
vAng = atan2d(Vd(:,2), Vd(:,1));
sets = g.chunkCorners;                 % the two vertex triplets (partition)
assert(isequal(sort(sets(:))', 1:6), 'group_eye:partition', 'chunk corners do not partition the hexagon');

% ------------------------------------------------------------ trial meta
M = B.main;
[tfB, locB] = ismember([tr.trial]', M.trial);
assert(all(tfB), 'group_eye:join', 'eye trials without a behavioural row');
meta = table();
meta.trial = [tr.trial]'; meta.block = [tr.block]';
meta.cell = categorical({tr.cell}');
meta.encodingType = [tr.encodingType]';
meta.nItems = arrayfun(@(a) numel(a.itemVertices), tr)';
meta.cueCount = [tr.cueCount]';
meta.cue1Vertex = [tr.firstCueVertex]';
meta.probedVertex = [tr.probedVertex]';
meta.cue1IsChunk = nan(n,1);
meta.probedIsChunk = [tr.probedIsChunk]';
meta.absErrDeg = [tr.absErrDeg]';
meta.hueErrorDeg = [tr.hueErrorDeg]';
meta.rt = M.rt(locB);
meta.timedOut = isnan(M.respHueDeg(locB));
meta.pctValid = T.qual.pctValid;
meta.include = R.meta.include;
meta.pupilOK = false(n,1);
meta.vertType = nan(n, 6);             % 1 chunk item, 0 independent item, NaN no item
for i = 1:n
    k = find(tr(i).itemVertices == tr(i).firstCueVertex, 1);
    meta.cue1IsChunk(i) = tr(i).itemIsChunk(k);
    meta.vertType(i, tr(i).itemVertices) = tr(i).itemIsChunk;
end
% cross-check against the design matrix's own coding (1 chunk, 2 independent)
assert(all(meta.cue1IsChunk == (M.firstCueTarget(locB) == 1)), 'group_eye:cue1Type', ...
    'first-cue item type disagrees with the design matrix');

% ------------------------------------------------------------ outputs
C.validN = zeros(n, nb, 'uint16');     % valid gaze samples per bin
C.coverN = zeros(n, nb, 'uint16');     % samples mapped to the bin at all
C.catN   = zeros(n, nb, 6, 'uint16');  % 1 cued 2 mate 3 other 4 empty 5 centre 6 elsewhere
C.biasSum = zeros(n, nb, 'single');  C.biasN = zeros(n, nb, 'uint16');
C.pupSum  = zeros(n, nb, 'single');  C.pupN  = zeros(n, nb, 'uint16');
C.nMates = zeros(n, 2); C.nOther = zeros(n, 2); C.nEmpty = zeros(n, 2);  % per reference
C.vertN  = zeros(n, nb, 6, 'uint16');  % valid samples in each vertex's AOI, whatever it held

hx = -opt.heatLimDeg : opt.heatBinDeg : opt.heatLimDeg; nh = numel(hx) - 1;
cellNames = {'A1','A2','A3','A4','A5','A6','B1','B2','C1','C2'};
nHE = numel(opt.heatEpochs);
H.sum = zeros(numel(cellNames), nHE, nh, nh);
H.nTrials = zeros(numel(cellNames), nHE);
heatEp = cellfun(@(s) find(strcmp(ep.name, s)), opt.heatEpochs);

evList = cell(n,1);

for i = 1:n
    a = tr(i);
    t = double(a.t);
    dx = R.drift.applied(i,1); dy = R.drift.applied(i,2);
    x = (a.x - dx - g.center(1)) / ppd;
    y = -(a.y - dy - g.center(2)) / ppd;
    valid = a.valid(:);
    blinkGaze = false(size(t));
    for b = 1:numel(a.blink.tstart)
        blinkGaze = blinkGaze | (t >= a.blink.tstart(b) - opt.gazeBlinkPadMs & ...
                                 t <= a.blink.tend(b) + opt.gazeBlinkPadMs);
    end
    valid = valid & ~blinkGaze;

    % ---- map samples onto the timeline
    anc = [a.ev.encoding - ep.dur(1), a.ev.encoding, a.ev.retention, a.ev.cue1, ...
           a.ev.cueInt, a.ev.cue2, a.ev.response];
    if isnan(anc(6)), anc(6) = a.ev.cueInt + ep.dur(5); end     % one-cue blank slot
    fin = anc + ep.dur;
    if ~isnan(a.ev.feedback), fin(7) = min(fin(7), a.ev.feedback); end
    tau = nan(size(t)); eIdx = zeros(size(t));
    for e = 1:numel(ep.name)
        if isnan(anc(e)), continue; end
        s = t >= anc(e) & t < fin(e);
        tau(s) = ep.start(e) + (t(s) - anc(e));
        eIdx(s) = e;
    end
    bi = floor((tau - edges(1)) / opt.binMs) + 1;
    inTL = ~isnan(tau) & bi >= 1 & bi <= nb;

    % ---- categories for both references
    refV = [a.firstCueVertex, a.probedVertex];
    items = a.itemVertices(:)';
    Dv = hypot(x - Vd(:,1)', y - Vd(:,2)');           % samples x 6
    [dmin, vmin] = min(Dv, [], 2);
    inAOI = dmin <= opt.aoiDeg;
    ecc = hypot(x, y);
    inCentre = ecc <= opt.centreDeg;
    cat2 = zeros(numel(t), 2);
    for r = 1:2
        [catOfVertex, nm, no, ne] = vertexCategories(refV(r), items, sets);
        C.nMates(i,r) = nm; C.nOther(i,r) = no; C.nEmpty(i,r) = ne;
        c = 6 * ones(numel(t), 1);
        c(inCentre) = 5;
        c(inAOI) = catOfVertex(vmin(inAOI));
        c(~valid) = 0;
        cat2(:,r) = c;
    end
    refOfSample = ones(numel(t),1);
    refOfSample(eIdx > 0) = ep.ref(eIdx(eIdx > 0));
    catS = cat2(sub2ind(size(cat2), (1:numel(t))', refOfSample));

    % gaze bias toward the reference vertex, degrees
    u = Vd(refV, :) ./ hypot(Vd(refV,1), Vd(refV,2));
    proj = x .* u(refOfSample,1) + y .* u(refOfSample,2);

    % ---- accumulate per bin
    okT = inTL;
    C.coverN(i,:) = accumarray(bi(okT), 1, [nb 1])';
    okV = okT & valid;
    C.validN(i,:) = accumarray(bi(okV), 1, [nb 1])';
    for k = 1:6
        C.catN(i,:,k) = accumarray(bi(okV), double(catS(okV) == k), [nb 1])';
    end
    for v = 1:6
        C.vertN(i,:,v) = accumarray(bi(okV), double(inAOI(okV) & vmin(okV) == v), [nb 1])';
    end
    okB = okV & ecc <= opt.maxEccDeg;
    C.biasSum(i,:) = accumarray(bi(okB), proj(okB), [nb 1])';
    C.biasN(i,:)   = accumarray(bi(okB), 1, [nb 1])';

    % ---- pupil: primary eye, blink edges removed, % change from baseline
    if g.primaryEye == 1, pu = a.pL; else, pu = a.pR; end
    pu = double(pu(:));
    blinkMask = false(size(t));
    for b = 1:numel(a.blink.tstart)
        blinkMask = blinkMask | (t >= a.blink.tstart(b) - opt.blinkPadMs & ...
                                 t <= a.blink.tend(b) + opt.blinkPadMs);
    end
    pu(blinkMask) = NaN;
    % Dilation-speed artefacts (after Kret & Sjak-Shie, 2019). Their MAD rule
    % collapses on EyeLink's integer area units, where most sample-to-sample
    % changes are exactly 0 and the MAD is 0, so a fixed physiological bound is
    % used instead: 0.5% of the trial's median area per ms (1% per 2 ms sample).
    % The fastest real pupil movement, the light reflex, changes area by well
    % under half that. Flagged samples are removed with 50 ms either side.
    pm = median(pu, 'omitnan');
    dp = abs(diff(pu)) ./ max(diff(t), 1) / pm;
    spd = max([NaN; dp], [dp; NaN]);
    bad = spd > opt.pupilMaxRelSpeed;
    if any(bad)
        pad = round(50 * fs / 1000);
        k = conv(double(bad), ones(2*pad+1, 1), 'same') > 0;
        pu(k) = NaN;
    end
    % Linear interpolation across removed stretches (blinks, artefacts) up to
    % pupilMaxGapMs, as is standard (Mathot et al., 2018). Without it a bin is
    % averaged over only the trials that did NOT blink there, which after a
    % display offset - when everyone blinks - is a biased, noisy subset.
    miss = isnan(pu);
    if any(miss) && sum(~miss) > 10
        dd = diff([false; miss; false]);
        g0 = find(dd == 1); g1 = find(dd == -1) - 1;
        fillv = interp1(t(~miss), pu(~miss), t, 'linear', NaN);
        for q = 1:numel(g0)
            if g0(q) > 1 && g1(q) < numel(pu) && (t(g1(q)+1) - t(g0(q)-1)) <= opt.pupilMaxGapMs
                pu(g0(q):g1(q)) = fillv(g0(q):g1(q));
            end
        end
    end
    bsel = okT & tau >= opt.baseMs(1) & tau < opt.baseMs(2) & ~isnan(pu);
    if sum(bsel) >= opt.minBaseSamp
        base = median(pu(bsel));
        pc = 100 * (pu - base) / base;
        okP = okT & ~isnan(pc);
        C.pupSum(i,:) = accumarray(bi(okP), pc(okP), [nb 1])';
        C.pupN(i,:)   = accumarray(bi(okP), 1, [nb 1])';
        meta.pupilOK(i) = true;
    end

    % ---- heatmaps in the cue-referenced frame, one sum per design cell
    ci = find(strcmp(cellNames, char(a.cell)));
    if meta.include(i) && ~isempty(ci)
        for h = 1:nHE
            e = heatEp(h);
            s = eIdx == e & valid;
            if sum(s) < 10, continue; end
            [xc, yc] = canonical(x(s), y(s), refV(ep.ref(e)), vAng, sets);
            Nh = histcounts2(yc, xc, hx, hx);
            H.sum(ci,h,:,:) = H.sum(ci,h,:,:) + reshape(Nh / sum(s), [1 1 nh nh]);
            H.nTrials(ci,h) = H.nTrials(ci,h) + 1;
        end
    end

    % ---- saccades and microsaccades
    evList{i} = detectEvents(a, t, x, y, tau, eIdx, fs, ppd, refV, ep, Vd, items, sets, opt, i);
end

EV = vertcat(evList{:});
if isempty(EV)
    EV = cell2table(cell(0,11), 'VariableNames', {'trialIdx','tau','epoch','amp','dir','isMicro','dirCat','onsetEcc','dirVertex','onsetX','onsetY'});
end

% ------------------------------------------------------------ bundle
E.subj = P.subj;
E.opt = opt;
E.ep = ep;  E.tBin = tBin; E.binEpoch = binEpoch; E.edges = edges;
E.meta = meta;
E.C = C;
E.events = EV;
E.heat = H; E.heat.cells = cellNames; E.heat.epochs = opt.heatEpochs; E.heat.edges = hx;
E.heat.radiusDeg = mean(hypot(Vd(:,1), Vd(:,2)));
E.geom = struct('pxPerDeg', ppd, 'pxPerDegTracker', g.pxPerDeg_tracker, ...
    'radiusDeg', E.heat.radiusDeg, 'sets', sets, 'vertexDeg', Vd, 'host', T.cfg.p.screenCal.host);
E.durations = d;

% ------------------------------------------------------------ report + cross-check
inc = meta.include;
fprintf('  %d trials, %d included (>= 70%% valid), pupil baseline on %d\n', ...
    n, sum(inc), sum(meta.pupilOK & inc));
fprintf('  events: %d microsaccades (%.2f/trial), %d saccades (%.2f/trial), median micro amp %.2f deg\n', ...
    sum(EV.isMicro), sum(EV.isMicro)/n, sum(~EV.isMicro), sum(~EV.isMicro)/n, median(EV.amp(EV.isMicro)));
% Centre dwell in the cue interval should reproduce stage4 closely - same drift
% correction, same radius. It is not exact: blink edges are removed here and
% stage4 keeps them, so differences of a few % on blink-heavy trials are expected.
w = strcmp(ep.name, 'cueInterval'); wb = binEpoch == find(w);
mine = sum(double(C.catN(:,wb,5)),2) ./ sum(double(C.validN(:,wb)),2);
theirs = R.dwell(:, strcmp({R.win.name}, 'cueInterval'), strcmp(R.cats, 'centre'));
ok = ~isnan(mine) & ~isnan(theirs);
fprintf('  cross-check vs stage4, cue-interval centre dwell: median |diff| %.4f, max %.4f over %d trials\n', ...
    median(abs(mine(ok) - theirs(ok))), max(abs(mine(ok) - theirs(ok))), sum(ok));

save(fullfile(P.resDir, sprintf('group_eye_sbj%s.mat', P.subj)), 'E', '-v7.3');
fprintf('  saved group_eye_sbj%s.mat\n', P.subj);
end

% =======================================================================
function [catOfVertex, nm, no, ne] = vertexCategories(ref, items, sets)
% Category of every hexagon vertex relative to the reference item:
%   1 the reference item, 2 its set-mates (other shown items in its triplet),
%   3 shown items in the other triplet, 4 vertices holding no item.
S = sets(any(sets == ref, 2), :);
catOfVertex = 4 * ones(6,1);
catOfVertex(items) = 3;
catOfVertex(intersect(S, items)) = 2;
catOfVertex(ref) = 1;
nm = sum(catOfVertex == 2); no = sum(catOfVertex == 3); ne = sum(catOfVertex == 4);
end

function [xc, yc] = canonical(x, y, ref, vAng, sets)
% Rotate so the reference vertex sits at 12 o'clock, then mirror triplets of the
% opposite handedness so every trial's triplet has the same shape. Mates then
% fall on a fixed set of positions whichever chunk or rotation the trial used.
phi = 90 - vAng(ref);
xc = x*cosd(phi) - y*sind(phi);
yc = x*sind(phi) + y*cosd(phi);
S = sets(any(sets == ref, 2), :);
if chirality(S) < 0, xc = -xc; end
end

function c = chirality(S)
% Vertex indices increase clockwise. Triplets here have cyclic gaps {1,2,3};
% starting after the 3-gap, the next gap is 1 (type +1) or 2 (mirror, -1).
s = sort(S(:))';
gaps = [s(2)-s(1), s(3)-s(2), s(1)+6-s(3)];
k = find(gaps == 3, 1);
assert(~isempty(k), 'group_eye:triplet', 'triplet %s is not a {1,2,3}-gap shape', mat2str(s));
c = 3 - 2*gaps(mod(k,3)+1);        % gap 1 -> +1, gap 2 -> -1
end

function T = detectEvents(a, t, x, y, tau, eIdx, fs, ppd, refV, ep, Vd, items, sets, opt, iTrial)
% Engbert & Kliegl (2003) binocular detection over the whole trial; every event
% is kept (micro- and regular saccades), classed by amplitude.
T = cell2table(cell(0,11), 'VariableNames', {'trialIdx','tau','epoch','amp','dir','isMicro','dirCat','onsetEcc','dirVertex','onsetX','onsetY'});
cand = cell(1,2);
eyes = {[a.xL(:) a.yL(:)], [a.xR(:) a.yR(:)]};
for e = 1:2
    if all(isnan(eyes{e}(:,1))), continue; end
    cand{e} = oneEye(eyes{e} / ppd, fs, opt);
end
if ~isempty(cand{1}) && ~isempty(cand{2})
    A = cand{1}; Bc = cand{2};
    Cm = zeros(0,2);
    for j = 1:size(A,1)
        o = find(Bc(:,1) <= A(j,2) & Bc(:,2) >= A(j,1));
        if ~isempty(o)
            Cm(end+1,:) = [min([A(j,1); Bc(o,1)]), max([A(j,2); Bc(o,2)])]; %#ok<AGROW>
        end
    end
elseif ~isempty(cand{1}), Cm = cand{1};
elseif ~isempty(cand{2}), Cm = cand{2};
else, return
end
if isempty(Cm), return; end

% blink edges produce spurious velocity spikes
bm = false(size(t));
for b = 1:numel(a.blink.tstart)
    bm = bm | (t >= a.blink.tstart(b) - opt.blinkPadMs & t <= a.blink.tend(b) + opt.blinkPadMs);
end

rows = cell(size(Cm,1), 11); k = 0;
for j = 1:size(Cm,1)
    i0 = Cm(j,1); i1 = Cm(j,2);
    if any(bm(i0:i1)) || eIdx(i0) == 0, continue; end
    if isnan(x(i0)) || isnan(x(i1)), continue; end
    ddx = x(i1) - x(i0); ddy = y(i1) - y(i0);        % degrees, y up
    amp = hypot(ddx, ddy);
    if amp < opt.minAmpDeg, continue; end
    dir = atan2d(ddy, ddx);
    r = refV(ep.ref(eIdx(i0)));
    [~, vNear] = min(abs(mod(dir - atan2d(Vd(:,2), Vd(:,1)) + 180, 360) - 180));
    cv = vertexCategories(r, items, sets);
    k = k + 1;
    rows(k,:) = {iTrial, tau(i0), eIdx(i0), amp, dir, amp < opt.microMaxDeg, cv(vNear), hypot(x(i0), y(i0)), vNear, x(i0), y(i0)};
end
rows = rows(1:k,:);
if k > 0
    T = cell2table(rows, 'VariableNames', {'trialIdx','tau','epoch','amp','dir','isMicro','dirCat','onsetEcc','dirVertex','onsetX','onsetY'});
end
end

function C = oneEye(xy, fs, opt)
% Returns [startIdx endIdx] of velocity events, degrees in, per-trial threshold.
C = zeros(0,2);
x = xy(:,1); y = xy(:,2); n = numel(x);
if n < 10, return; end
dt = 1/fs;
vx = nan(n,1); vy = nan(n,1); i = 3:n-2;
vx(i) = (x(i+2) + x(i+1) - x(i-1) - x(i-2)) / (6*dt);
vy(i) = (y(i+2) + y(i+1) - y(i-1) - y(i-2)) / (6*dt);
sx = medSD(vx); sy = medSD(vy);
if ~(sx > 0 && sy > 0), return; end
test = (vx/(opt.lambda*sx)).^2 + (vy/(opt.lambda*sy)).^2 > 1;
test(isnan(test)) = false;
dd = diff([false; test; false]);
s = find(dd == 1); e = find(dd == -1) - 1;
keep = (e - s + 1) >= max(2, round(opt.minDurMs/1000*fs));
s = s(keep); e = e(keep);
if isempty(s), return; end
% Merge events closer than minIsiMs. Written as a running merge so a chain of
% three or more close events collapses into ONE event spanning all of them.
gap = round(opt.minIsiMs/1000*fs);
S2 = s(1); E2 = e(1);
for j = 2:numel(s)
    if s(j) - E2(end) < gap
        E2(end) = e(j);
    else
        S2(end+1,1) = s(j); E2(end+1,1) = e(j); %#ok<AGROW>
    end
end
C = [S2 E2];
end

function s = medSD(v)
v = v(~isnan(v));
if numel(v) < 10, s = 0; return; end
s = sqrt(median(v.^2) - median(v)^2);
if ~isreal(s) || isnan(s), s = 0; end
end

function o = setdefaults(o, d)
f = fieldnames(d);
for i = 1:numel(f)
    if ~isfield(o, f{i}), o.(f{i}) = d.(f{i}); end
end
end
