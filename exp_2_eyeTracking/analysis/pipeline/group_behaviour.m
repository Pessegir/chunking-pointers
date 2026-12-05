function G = group_behaviour(subjs, pilots)
%GROUP_BEHAVIOUR  Session comparison and behavioural descriptives across participants.
%
%   G = group_behaviour({'51','61','62'}, {'88'})
%
%   subjs   sessions that ran the current main-phase design; pooled
%   pilots  sessions shown in the version comparison only
%
% Behaviour is reported as ABSOLUTE ANGULAR ERROR in degrees, never as a hit
% rate. A 30 deg tolerance throws away most of the information a continuous
% wheel collects, and the tolerance itself is arbitrary. Chance |error| is 90 deg.
%
% Every N below counts the trials that actually entered that number. Timeouts
% (no response before the deadline) have no error and are excluded from error
% statistics; they are counted separately, never silently dropped.

if nargin < 1, subjs = {'51','61','62'}; end
if nargin < 2, pilots = {'88'}; end
sessAll = [pilots(:)', subjs(:)'];

G.subjs = subjs; G.pilots = pilots;
G.sess = table();
for s = 1:numel(sessAll)
    G.sess = [G.sess; sessionRow(sessAll{s}, ismember(sessAll{s}, pilots))]; %#ok<AGROW>
end

% ------------------------------------------------------------ pooled sessions
Bs = cell(numel(subjs),1);
for s = 1:numel(subjs)
    P = paths_r0013(subjs{s});
    Bs{s} = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
end
G.groups = groupDefs();
G.desc = describe(Bs, G.groups, subjs);
G.mix  = mixtures(Bs, subjs);
G.swap = swapModels(Bs, subjs);
G.errDist = errorDistributions(Bs);
G.famil = familiarity(Bs, subjs);
G.learnCurves = learningCurves(sessAll);
G.rt = rtSummary(sessAll);

P = paths_r0013(subjs{1});
save(fullfile(P.resDir, 'group_behaviour.mat'), 'G');
fprintf('  saved group_behaviour.mat\n');
end

% =======================================================================
function r = sessionRow(subj, isPilot)
P = paths_r0013(subj);
B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
S = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)), 'T'); T = S.T;
D = getfield(load(fullfile(P.resDir, sprintf('drift_sbj%s.mat', P.subj))), 'D');
p = B.cfg.p; M = B.main;

r = table();
r.subj = {P.subj};
r.isPilot = isPilot;
if p.durations.cueInterval < 1
    r.version = {'pilot'};
elseif isfield(p, 'responseDeadline') && isfield(p, 'nStudyTrials')
    r.version = {'v6x'};
else
    r.version = {'v5x'};
end
try
    r.date = {char(datetime(T.hdr.recDate, 'InputFormat', 'eee MMM d HH:mm:ss yyyy', 'Locale', 'en_US', 'Format', 'yyyy-MM-dd'))};
catch
    r.date = {T.hdr.recDate};
end
r.host = {p.screenCal.host};
r.tracker = {regexprep(T.hdr.trackerVersion, '^EYELINK II CL (v[\d.]+).*$', '$1')};
r.distanceCm = p.screenCal.distanceCm;
r.pxPerDegCal = T.geom.pxPerDeg_screenCal;
r.pxPerDegTracker = T.geom.pxPerDeg_tracker;
r.radiusDeg = T.geom.radius / T.geom.pxPerDeg;
r.cueIntervalMs = 1000 * p.durations.cueInterval;

% learning
lw = load(fullfile(P.dataDir, ['sbj_' P.subj '_r0013LP_workspace.mat']), 'data_LP2');
planned = size(lw.data_LP2, 1);
L = B.learn;
r.learnTrials = height(L);
r.learnPlanned = planned;
% A trimmed file (v6x after the trailing-row fix) has as many rows as trials run,
% so "fewer rows than planned" cannot tell a criterion stop from a full run.
% The v6x design maximum is 72; older sessions preallocated to their maximum.
maxTrials = planned;
if strcmp(r.version{1}, 'v6x'), maxTrials = 72; end
r.learnCriterion = height(L) < maxTrials;
le = abs(wrapTo180(B.cfg.poolHueTrue(L.respColor) - B.cfg.poolHueTrue(L.cuedColor)));
cueOnly = ~L.encodingShown;
r.learnErrCueOnly = mean(le(cueOnly));
last = max(1, height(L)-11):height(L);
r.learnErrLast12 = mean(le(last));

% main phase
r.mainTrials = height(M);
answered = ~isnan(M.respHueDeg);
r.timeouts = sum(~answered);
r.meanAbsErr = mean(M.absErrDeg(answered));
r.rtMedian = median(M.rt(answered));
r.rtP90 = prctile(M.rt(answered), 90);
r.rtMax = max(M.rt(answered));
r.mainMinutes = (T.main(end).ev.trialEnd - T.main(1).ev.trialStart) / 60000;

% data quality
Q = T.qual;
r.validPct = median(Q.pctValid);
r.trialsExcluded = sum(Q.pctValid < 70);
r.blinksPerTrial = mean(Q.nBlink);
r.offsetDeg = D.medianOffsetDeg;
r.msgLost = T.msgLoss.totalLost;
r.trialsMsgLost = T.msgLoss.nTrialsAffected;

% marker timing: worst deviation from nominal among the in-trial intervals,
% with the pre-encoding fixation (known +33 ms flip delay) reported separately
tr = T.main; d = 1000 * [p.durations.encoding p.durations.retention ...
    p.durations.firstCue p.durations.cueInterval p.durations.secondCue];
pairs = {'encoding','retention',d(1); 'retention','cue1',d(2); 'cue1','cueInt',d(3); ...
         'cueInt','cue2',d(4); 'cue2','preResp',d(5)};
dev = nan(size(pairs,1),1);
for k = 1:size(pairs,1)
    v = arrayfun(@(a) a.ev.(pairs{k,2}) - a.ev.(pairs{k,1}), tr);
    dev(k) = median(v(~isnan(v))) - pairs{k,3};
end
r.timingWorstMs = max(abs(dev));
v = arrayfun(@(a) a.ev.encoding - a.ev.trialfix, tr);
r.preEncodingMs = median(v(~isnan(v)));
r.preEncodingNominalMs = 1000 * p.durations.preEncoding;

% luminance control block
f = fullfile(P.resDir, sprintf('lumcontrol_sbj%s.mat', P.subj));
r.controlTrials = 0; r.controlSplitRmin = NaN;
if exist(f, 'file') == 2
    q = load(f); fn = fieldnames(q); Lc = q.(fn{1});
    if Lc.available
        r.controlTrials = sum(Lc.n);
        r.controlSplitRmin = min(Lc.splitR);
    end
end
end

% -----------------------------------------------------------------------
function g = groupDefs()
% name, section, predicate on the main table. Order is the report order.
g = struct('name', {}, 'section', {}, 'sel', {}, 'probe', {});
add = @(g, nm, sec, f, pr) [g, struct('name', nm, 'section', sec, 'sel', f, 'probe', pr)];
g = add(g, 'All trials', 'Overall', @(M) true(height(M),1), '');
g = add(g, '3 items, chunk (B1, B2)', 'By display', @(M) M.encodingType == 2, 'C');
g = add(g, '3 items, independent (C1, C2)', 'By display', @(M) M.encodingType == 3, 'I');
g = add(g, '6 items, chunk probed', 'By display', @(M) M.encodingType == 1 & M.probedIsChunk == 1, 'C');
g = add(g, '6 items, independent probed', 'By display', @(M) M.encodingType == 1 & M.probedIsChunk == 0, 'I');
g = add(g, 'A1  6 items, cue -> C', 'One cue', @(M) M.cell == 'A1', 'C');
g = add(g, 'A2  6 items, cue -> I', 'One cue', @(M) M.cell == 'A2', 'I');
g = add(g, 'B1  3 items, cue -> C', 'One cue', @(M) M.cell == 'B1', 'C');
g = add(g, 'C1  3 items, cue -> I', 'One cue', @(M) M.cell == 'C1', 'I');
g = add(g, 'A3  6 items, C -> C', 'Two cues', @(M) M.cell == 'A3', 'C');
g = add(g, 'A5  6 items, C -> I', 'Two cues', @(M) M.cell == 'A5', 'I');
g = add(g, 'A6  6 items, I -> C', 'Two cues', @(M) M.cell == 'A6', 'C');
g = add(g, 'A4  6 items, I -> I', 'Two cues', @(M) M.cell == 'A4', 'I');
g = add(g, 'B2  3 items, C -> C', 'Two cues', @(M) M.cell == 'B2', 'C');
g = add(g, 'C2  3 items, I -> I', 'Two cues', @(M) M.cell == 'C2', 'I');
end

function D = describe(Bs, groups, subjs)
nS = numel(Bs); nG = numel(groups);
D.n = nan(nG, nS); D.nTimeout = nan(nG, nS);
D.mean = nan(nG, nS); D.sd = nan(nG, nS); D.median = nan(nG, nS);
D.circSD = nan(nG, nS);
for s = 1:nS
    M = Bs{s}.main;
    for k = 1:nG
        sel = groups(k).sel(M);
        e = M.absErrDeg(sel);
        ans_ = ~isnan(M.respHueDeg(sel));
        D.n(k,s) = sum(ans_);
        D.nTimeout(k,s) = sum(~ans_);
        D.mean(k,s) = mean(e(ans_));
        D.sd(k,s) = std(e(ans_));                   % across trials
        D.median(k,s) = median(e(ans_));
        D.circSD(k,s) = circSD(M.hueErrorDeg(sel & ~isnan(M.respHueDeg)));
    end
end
D.groupMean = mean(D.mean, 2);
D.groupSD = std(D.mean, 0, 2);                      % across participant means
D.subjs = subjs;
end

% -----------------------------------------------------------------------
function X = mixtures(Bs, subjs)
% Two-component mixture (von Mises memory + uniform guessing) per participant,
% on groupings large enough to fit: set size / probed type, >= 48 trials.
H = fig_helpers();
defs = { '3 items, chunk',            @(M) M.encodingType == 2; ...
         '3 items, independent',      @(M) M.encodingType == 3; ...
         '6 items, chunk probed',     @(M) M.encodingType == 1 & M.probedIsChunk == 1; ...
         '6 items, independent probed', @(M) M.encodingType == 1 & M.probedIsChunk == 0 };
X.names = defs(:,1);
nS = numel(Bs);
X.guess = nan(size(defs,1), nS); X.sd = X.guess; X.n = X.guess;
for s = 1:nS
    M = Bs{s}.main;
    for k = 1:size(defs,1)
        sel = defs{k,2}(M) & ~isnan(M.respHueDeg);
        f = H.mixtureFit(M.hueErrorDeg(sel));
        X.guess(k,s) = f.guessRate; X.sd(k,s) = f.sdDeg; X.n(k,s) = f.n;
    end
end
X.subjs = subjs;
end

% -----------------------------------------------------------------------
function W = swapModels(Bs, subjs)
% Swap model on 6-item displays (after Bays, Catalao & Husain, 2009), fitted by
% maximum likelihood per participant and probed-item type. Components:
%   target
%   the FIRST-cued item, on two-cue trials   (reporting the earlier cue)
%   each UNCUED set-mate of the probed item  (same triplet)
%   each UNCUED item of the other triplet
%   uniform guessing
% Swap rates are PER ITEM, so classes of 1, 2 or 3 items compare directly.
%
% The first-cued item gets its own component because it is not neutral: on a
% within-set two-cue trial it IS a set-mate, on an across-set trial it is in the
% other triplet. Folding it into either class would turn "reported the first
% cue" into an apparent within-set or across-set swap preference.
%
% Mean hue distance from the target to each class is kept beside the rates: a
% class whose hues sit nearer the target draws responses for that reason alone.
W.names = {'6 items, chunk probed', '6 items, independent probed'};
nS = numel(Bs);
fld = {'pT','qCue1','qMate','qOther','pU','sdDeg','n','nTwoCue','distCue1','distMate','distOther'};
for f = fld, W.(f{1}) = nan(2, nS); end
for s = 1:nS
    B = Bs{s}; M = B.main; sets = B.cfg.ChunkCornerSet; hue = deg2rad(B.cfg.poolHueTrue);
    for k = 1:2
        sel = find(M.encodingType == 1 & M.probedIsChunk == (2-k) & ~isnan(M.respHueDeg));
        nT = numel(sel);
        X = deg2rad(M.respHueDeg(sel));
        Tg = nan(nT,1); C1 = nan(nT,1); NM = nan(nT,2); NO = nan(nT,3);
        for j = 1:nT
            i = sel(j);
            v = M.itemVertices(i,:); pidx = M.itemPoolIdx(i,:);
            pv = M.probedVertex(i);
            S = sets(any(sets == pv, 2), :);
            cued = pv;
            Tg(j) = hue(pidx(v == pv));
            if M.cueCount(i) == 2
                c1 = M.firstCueVertex(i); cued = [pv c1];
                C1(j) = hue(pidx(v == c1));
            end
            m = setdiff(intersect(S, v), cued);  o = setdiff(setdiff(v, S), cued);
            NM(j,1:numel(m)) = hue(pidx(ismember(v, m)));
            NO(j,1:numel(o)) = hue(pidx(ismember(v, o)));
        end
        fit = swapFit(X, Tg, C1, NM, NO);
        W.pT(k,s) = fit.p(1); W.qCue1(k,s) = fit.p(2); W.qMate(k,s) = fit.p(3);
        W.qOther(k,s) = fit.p(4); W.pU(k,s) = fit.meanU; W.sdDeg(k,s) = fit.sdDeg;
        W.n(k,s) = nT; W.nTwoCue(k,s) = sum(~isnan(C1));
        W.distCue1(k,s)  = rad2deg(mean(abs(angle(exp(1i*(C1 - Tg)))), 'omitnan'));
        W.distMate(k,s)  = rad2deg(mean(abs(angle(exp(1i*(NM - Tg)))), 'all', 'omitnan'));
        W.distOther(k,s) = rad2deg(mean(abs(angle(exp(1i*(NO - Tg)))), 'all', 'omitnan'));
    end
end
W.subjs = subjs;
end

function fit = swapFit(X, T, C1, NM, NO)
% Maximum likelihood with fmincon. Parameters [pT qCue1 qMate qOther kappa].
% Each trial's non-uniform weight must stay <= 1; that is linear in the
% parameters given the trial's item counts, so one constraint per distinct count.
hasC = ~isnan(C1); nM = sum(~isnan(NM),2); nO = sum(~isnan(NO),2);
combos = unique([hasC nM nO], 'rows');
A = [ones(size(combos,1),1), combos, zeros(size(combos,1),1)];
b = ones(size(combos,1),1);
nll = @(q) swapNLL(q, X, T, C1, NM, NO, hasC, nM, nO);
opts = optimoptions('fmincon', 'Display', 'off', 'Algorithm', 'sqp');
starts = [0.8 0.05 0.02 0.02 8; 0.5 0.1 0.05 0.05 4; 0.3 0.05 0.05 0.05 2; 0.9 0 0 0 15];
best = inf; bp = nan(1,5);
for st = 1:size(starts,1)
    try
        [q, v] = fmincon(nll, starts(st,:), A, b, [], [], [0 0 0 0 0.05], [1 1 1 1 300], [], opts);
        if v < best, best = v; bp = q; end
    catch
    end
end
fit.p = bp;
fit.meanU = mean(1 - bp(1) - bp(2)*hasC - bp(3)*nM - bp(4)*nO);
fit.sdDeg = rad2deg(sqrt(-2*log(besseli(1,bp(5),1)/besseli(0,bp(5),1))));
fit.nll = best;
end

function v = swapNLL(q, X, T, C1, NM, NO, hasC, nM, nO)
k = q(5);
vmd = @(d) exp(k*(cos(d) - 1)) / (2*pi*besseli(0, k, 1));   % scaled Bessel: stable at large k
LT = vmd(X - T);
LC = vmd(X - C1); LC(~hasC) = 0;
LM = vmd(X - NM); LM(isnan(LM)) = 0;
LO = vmd(X - NO); LO(isnan(LO)) = 0;
u = 1 - q(1) - q(2)*hasC - q(3)*nM - q(4)*nO;
L = q(1)*LT + q(2)*LC + q(3)*sum(LM,2) + q(4)*sum(LO,2) + max(u,0)/(2*pi);
v = -sum(log(max(L, realmin)));
end

% -----------------------------------------------------------------------
function F = familiarity(Bs, subjs)
% What the current design allows toward the familiarity question.
%
% The clean test - the same colour at the same vertex, once as a chunk member
% and once not - does not exist in this design: chunk colours never appear as
% independent items, and each always sits at its learned vertex. Two weaker
% checks are possible.
%
% 1. Exposure dose-response for INDEPENDENT items. Independent colours are drawn
%    fresh on every trial, so each colour-vertex pairing recurs a varying number
%    of times (about 17 times over the session). If familiarity with a specific
%    colour at a specific place improves recall, independent items whose pairing
%    has been seen more often should be recalled better. Trial number is in the
%    model so general practice is not mistaken for pairing familiarity. Chunk
%    pairings reach ~100 main-phase presentations plus the learning phase, far
%    beyond this range, so a flat slope argues against pairing familiarity only
%    within the range tested.
% 2. The chunk advantage across blocks. Independent colours become familiar as
%    the session goes on; if colour familiarity drove the advantage it should
%    shrink from block 1 to block 6.
F.subjs = subjs;
nS = numel(Bs);
F.slopePair = nan(1,nS); F.slopePairLo = F.slopePair; F.slopePairHi = F.slopePair;
F.slopeColour = F.slopePair; F.slopeColourLo = F.slopePair; F.slopeColourHi = F.slopePair;
F.expRange = nan(nS,2); F.nTrials = nan(1,nS);
F.advBlock = nan(nS, 6);
F.advSlope = nan(1,nS); F.advSlopeLo = F.advSlope; F.advSlopeHi = F.advSlope;
rng(21, 'twister');
for s = 1:nS
    M = Bs{s}.main; n = height(M);
    cntPair = zeros(6, 12); cntCol = zeros(1, 12);
    pairExp = nan(n,1); colExp = nan(n,1);
    [~, ord] = sort(M.trial);
    for jj = ord'
        v = M.itemVertices(jj,:); pc = M.itemPoolIdx(jj,:); ok = ~isnan(v);
        pv = M.probedVertex(jj); pcol = pc(v == pv);
        pairExp(jj) = cntPair(pv, pcol); colExp(jj) = cntCol(pcol);
        for q = find(ok)
            cntPair(v(q), pc(q)) = cntPair(v(q), pc(q)) + 1;
            cntCol(pc(q)) = cntCol(pc(q)) + 1;
        end
    end
    sel = M.encodingType == 1 & M.probedIsChunk == 0 & ~isnan(M.respHueDeg);
    y = M.absErrDeg(sel); X1 = pairExp(sel); X2 = colExp(sel); tn = M.trial(sel);
    F.nTrials(s) = sum(sel); F.expRange(s,:) = [min(X1) max(X1)];
    fitb = @(idx) regress(y(idx), [ones(numel(idx),1), X1(idx)/10, tn(idx)/100]);
    fitc = @(idx) regress(y(idx), [ones(numel(idx),1), X2(idx)/10, tn(idx)/100]);
    b = fitb((1:numel(y))'); F.slopePair(s) = b(2);
    c = fitc((1:numel(y))'); F.slopeColour(s) = c(2);
    bb = zeros(2000,1); cc = bb;
    for k = 1:2000
        idx = randi(numel(y), numel(y), 1);
        t1 = fitb(idx); bb(k) = t1(2); t2 = fitc(idx); cc(k) = t2(2);
    end
    F.slopePairLo(s) = prctile(bb, 2.5); F.slopePairHi(s) = prctile(bb, 97.5);
    F.slopeColourLo(s) = prctile(cc, 2.5); F.slopeColourHi(s) = prctile(cc, 97.5);

    six = M.encodingType == 1 & ~isnan(M.respHueDeg);
    for bk = 1:6
        inB = six & M.block == bk;
        F.advBlock(s,bk) = mean(M.absErrDeg(inB & M.probedIsChunk == 0)) - mean(M.absErrDeg(inB & M.probedIsChunk == 1));
    end
    % slope of the advantage across blocks, trial-level bootstrap
    trI = find(six); blk = M.block(trI); isC = M.probedIsChunk(trI) == 1; e = M.absErrDeg(trI);
    advOf = @(k) arrayfun(@(bk) mean(e(k(blk(k) == bk & ~isC(k)))) - mean(e(k(blk(k) == bk & isC(k)))), 1:6);
    pf = polyfit(1:6, F.advBlock(s,:), 1); F.advSlope(s) = pf(1);
    bs = zeros(2000,1);
    for k = 1:2000
        kk = randi(numel(trI), numel(trI), 1);
        a = advOf(kk);
        if any(isnan(a)), bs(k) = NaN; continue; end
        q = polyfit(1:6, a, 1); bs(k) = q(1);
    end
    F.advSlopeLo(s) = prctile(bs, 2.5); F.advSlopeHi(s) = prctile(bs, 97.5);
end
end

% -----------------------------------------------------------------------
function Ed = errorDistributions(Bs)
% Signed errors pooled across the pooled sessions, split for the histogram figure.
Ed.edges = -180:15:180;
defs = { '6 items, chunk probed',       @(M) M.encodingType == 1 & M.probedIsChunk == 1; ...
         '6 items, independent probed', @(M) M.encodingType == 1 & M.probedIsChunk == 0; ...
         '3 items, chunk',              @(M) M.encodingType == 2; ...
         '3 items, independent',        @(M) M.encodingType == 3 };
Ed.names = defs(:,1);
Ed.err = cell(size(defs,1), numel(Bs));
for s = 1:numel(Bs)
    M = Bs{s}.main;
    for k = 1:size(defs,1)
        sel = defs{k,2}(M) & ~isnan(M.respHueDeg);
        Ed.err{k,s} = M.hueErrorDeg(sel);
    end
end
end

function Lc = learningCurves(sessAll)
Lc = struct('subj', {}, 'err', {}, 'encodingShown', {}, 'version', {});
for s = 1:numel(sessAll)
    P = paths_r0013(sessAll{s});
    B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
    L = B.learn;
    e = abs(wrapTo180(B.cfg.poolHueTrue(L.respColor) - B.cfg.poolHueTrue(L.cuedColor)));
    Lc(s).subj = P.subj; Lc(s).err = e; Lc(s).encodingShown = L.encodingShown; %#ok<AGROW>
end
end

function R = rtSummary(sessAll)
R = struct('subj', {}, 'rt', {}, 'timeouts', {}, 'deadline', {});
for s = 1:numel(sessAll)
    P = paths_r0013(sessAll{s});
    B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
    M = B.main; a = ~isnan(M.respHueDeg);
    dl = NaN; if isfield(B.cfg.p, 'responseDeadline'), dl = B.cfg.p.responseDeadline; end
    R(s).subj = P.subj; R(s).rt = M.rt(a); R(s).timeouts = sum(~a); R(s).deadline = dl; %#ok<AGROW>
end
end

% -----------------------------------------------------------------------
function s = circSD(errDeg)
e = deg2rad(errDeg(~isnan(errDeg)));
if isempty(e), s = NaN; return; end
s = rad2deg(sqrt(-2*log(abs(mean(exp(1i*e))))));
end

function y = wrapTo180(x)
y = mod(x + 180, 360) - 180;
end
