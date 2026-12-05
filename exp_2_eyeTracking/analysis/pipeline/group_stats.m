function S = group_stats(subjs, opt)
%GROUP_STATS  Planned within-participant tests, and what they license about
%             the population.
%
%   S = group_stats({'51','61','62'})
%
% WHY WITHIN-PARTICIPANT
% With three participants a between-participant test (t-test on participant
% means) has 2 degrees of freedom: t must exceed 4.30 for p < .05 and a real,
% moderate effect would almost never reach it. A non-significant result would
% say nothing, a significant one would be fragile. Each participant, though,
% contributes ~250 trials, which is plenty for a test WITHIN that participant.
% So every contrast is tested inside each participant (a replication design,
% Smith & Little, 2018), and the across-participant summary is a statement of
% population PREVALENCE (Ince et al., 2021): given k of n participants show the
% effect individually, what proportion of the population plausibly would.
%
% Tests are permutation tests on trial-level values (10 000 label shuffles or
% sign flips), two-sided, with percentile bootstrap 95% CIs on the effect in its
% natural unit. The primary family is Holm-corrected within each participant.
% Everything not in this file is descriptive.

if nargin < 1, subjs = {'51','61','62'}; end
if nargin < 2, opt = struct(); end
if ~isfield(opt, 'nPerm'), opt.nPerm = 10000; end
if ~isfield(opt, 'nBoot'), opt.nBoot = 5000; end
if ~isfield(opt, 'seed'),  opt.seed = 13; end
rng(opt.seed, 'twister');

tests = testDefs();
nS = numel(subjs); nT = numel(tests);
S.tests = tests; S.subjs = subjs; S.opt = opt;
S.effect = nan(nT, nS); S.lo = nan(nT, nS); S.hi = nan(nT, nS);
S.p = nan(nT, nS); S.pHolm = nan(nT, nS);
S.nX = nan(nT, nS); S.nY = nan(nT, nS); S.meanX = nan(nT, nS); S.meanY = nan(nT, nS);
S.cells = cell(nT, nS);                 % interaction tests: the four condition means

for s = 1:nS
    P = paths_r0013(subjs{s});
    B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B');
    E = getfield(load(fullfile(P.resDir, sprintf('group_eye_sbj%s.mat', P.subj))), 'E');
    A = group_eyeagg({E}, 'pairs');                  % any section; only A.trial is used
    TE = A.trial{1};
    for t = 1:nT
        rng(opt.seed + 1000*t + s, 'twister');     % each test reproducible on its own
        [x, y, kind] = tests(t).data(B.main, TE, E.ep, E);
        switch kind
            case 'two'
                r = twoSample(x, y, opt);
            case 'one'
                r = oneSample(x, opt);
            case 'oneMasked'
                r = oneSample(x(y), opt);
            case 'cueDir'
                r = cueDirTest(x, y, opt);
            case 'interaction'
                r = interactionTest(x, opt);
        end
        S.effect(t,s) = r.eff; S.lo(t,s) = r.lo; S.hi(t,s) = r.hi; S.p(t,s) = r.p;
        S.nX(t,s) = r.nX; S.nY(t,s) = r.nY; S.meanX(t,s) = r.mX; S.meanY(t,s) = r.mY;
        if isfield(r, 'cells'), S.cells{t,s} = r.cells; end
    end
    prim = find(strcmp({tests.family}, 'primary'));
    S.pHolm(prim, s) = holm(S.p(prim, s));
end

% prevalence: significant AND in the predicted direction
S.alphaDirectional = 0.025;
S.k = nan(nT,1); S.prevMAP = nan(nT,1); S.prevLo = nan(nT,1); S.prevHi = nan(nT,1);
S.nPredicted = nan(nT,1);
for t = 1:nT
    if tests(t).predictedSign == 0          % no directional prediction: any significant effect counts
        dirOK = true(1, nS); a = 0.05;
    else
        dirOK = sign(S.effect(t,:)) == tests(t).predictedSign; a = S.alphaDirectional;
    end
    S.nPredicted(t) = sum(dirOK);
    S.k(t) = sum(dirOK & S.p(t,:) < 0.05);
    [S.prevMAP(t), S.prevLo(t), S.prevHi(t)] = prevalence(S.k(t), nS, a);
end

% Descriptive diagnostic for M1: are away-directed microsaccades returns from the
% cued side? For central-onset cue-interval microsaccades, the onset position
% along the cued direction, for those pointing toward (within 60 deg) vs away
% (beyond 120 deg); and the toward-cue share when onsets are within 0.75 deg.
S.m1diag = struct('nToward', nan(1,nS), 'nAway', nan(1,nS), 'posToward', nan(1,nS), ...
    'posAway', nan(1,nS), 'nNear', nan(1,nS), 'nearTowardPct', nan(1,nS), 'nearAwayPct', nan(1,nS), 'keptPct', nan(1,nS));
for s = 1:nS
    P = paths_r0013(subjs{s});
    E = getfield(load(fullfile(P.resDir, sprintf('group_eye_sbj%s.mat', P.subj))), 'E');
    ev = E.events; m = E.meta; kCI = find(strcmp(E.ep.name, 'cueInterval'));
    all = ev.isMicro & ev.epoch == kCI & m.include(ev.trialIdx);
    q = all & ev.onsetEcc <= 2;
    va = atan2d(E.geom.vertexDeg(:,2), E.geom.vertexDeg(:,1));
    cv = m.cue1Vertex(ev.trialIdx(q));
    rel = mod(ev.dir(q) - va(cv) + 180, 360) - 180;
    u = E.geom.vertexDeg(cv,:) ./ hypot(E.geom.vertexDeg(cv,1), E.geom.vertexDeg(cv,2));
    proj = ev.onsetX(q) .* u(:,1) + ev.onsetY(q) .* u(:,2);
    tw = abs(rel) < 60; aw = abs(rel) > 120; nr = ev.onsetEcc(q) <= 0.75;
    S.m1diag.nToward(s) = sum(tw); S.m1diag.nAway(s) = sum(aw);
    S.m1diag.posToward(s) = mean(proj(tw)); S.m1diag.posAway(s) = mean(proj(aw));
    S.m1diag.nNear(s) = sum(nr); S.m1diag.nearTowardPct(s) = 100*mean(abs(rel(nr)) < 30);
    S.m1diag.nearAwayPct(s) = 100*mean(abs(rel(nr)) > 150);
    S.m1diag.keptPct(s) = 100*sum(q)/sum(all);
end

P = paths_r0013(subjs{1});
save(fullfile(P.resDir, 'group_stats.mat'), 'S');
fprintf('  saved group_stats.mat\n');
for t = 1:nT
    fprintf('  %-4s %-58s', tests(t).id, tests(t).name);
    fprintf(' %+7.2f [p %.3g]', [S.effect(t,:); S.p(t,:)]);
    fprintf('  k=%d/%d  prevalence MAP %.2f, 96%% HPDI [%.2f %.2f]\n', S.k(t), nS, S.prevMAP(t), S.prevLo(t), S.prevHi(t));
end
end

% =======================================================================
function T = testDefs()
% Families: 'primary' (planned, Holm-corrected within participant),
% 'secondary' (planned design contrasts, uncorrected), 'exploratory' (noticed
% in these data - reported so it can be pre-registered, not as evidence).
T = struct('id',{},'name',{},'unit',{},'family',{},'predictedSign',{},'data',{},'xLabel',{},'yLabel',{});
e = @(ep, nm) find(strcmp(ep.name, nm));
six = @(TE) TE.meta.include & TE.meta.nItems == 6;
ansd = @(M) ~isnan(M.respHueDeg);
cueC = @(TE) six(TE) & TE.meta.cue1IsChunk == 1;
cueI = @(TE) six(TE) & TE.meta.cue1IsChunk == 0;
% per-item looking at ALL chunk / independent items of a 6-item display
% (cued item included), from the role categories of an epoch scored against cue 1
chunkAll = @(TE, k) ifelse(TE.meta.cue1IsChunk == 1, (TE.cued(:,k) + 2*TE.mate(:,k))/3, TE.other(:,k));
indepAll = @(TE, k) ifelse(TE.meta.cue1IsChunk == 0, (TE.cued(:,k) + 2*TE.mate(:,k))/3, TE.other(:,k));

T(end+1) = struct('id','B1', 'name','Recall error, 6-item displays: chunk item probed minus independent item probed', ...
    'unit','deg', 'family','primary', 'predictedSign',-1, ...
    'data', @(M,TE,ep,E) deal(M.absErrDeg(M.encodingType==1 & M.probedIsChunk==1 & ansd(M)), ...
                              M.absErrDeg(M.encodingType==1 & M.probedIsChunk==0 & ansd(M)), 'two'), ...
    'xLabel','chunk probed', 'yLabel','independent probed');
T(end+1) = struct('id','G1', 'name','Gaze position toward the first-cued location: cue interval minus retention, same trial', ...
    'unit','deg', 'family','primary', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(TE.bias(TE.meta.include, e(ep,'cueInterval')) - TE.bias(TE.meta.include, e(ep,'retention')), [], 'one'), ...
    'xLabel','all trials', 'yLabel','');
T(end+1) = struct('id','G2', 'name','Looking at uncued items after cue 1, item-type balanced (6 items): chunk cue minus independent cue', ...
    'unit','% per item', 'family','primary', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(TE.chunkU(cueC(TE), e(ep,'cueInterval')) + TE.indepU(cueC(TE), e(ep,'cueInterval')), ...
                              TE.chunkU(cueI(TE), e(ep,'cueInterval')) + TE.indepU(cueI(TE), e(ep,'cueInterval')), 'two'), ...
    'xLabel','chunk cued', 'yLabel','independent cued');
T(end+1) = struct('id','M1', 'name','Microsaccades toward the first-cued location in the cue interval (central fixation), minus chance', ...
    'unit','% points', 'family','primary', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(cueDirEvents(E, e(ep,'cueInterval'), TE), E.meta.cue1Vertex, 'cueDir'), ...
    'xLabel','all trials', 'yLabel','');
T(end+1) = struct('id','P1', 'name','Pupil in the cue interval, 6-item displays: chunk cue minus independent cue', ...
    'unit','% change', 'family','primary', 'predictedSign',-1, ...
    'data', @(M,TE,ep,E) deal(TE.pupil(cueC(TE), e(ep,'cueInterval')), TE.pupil(cueI(TE), e(ep,'cueInterval')), 'two'), ...
    'xLabel','chunk cued', 'yLabel','independent cued');
T(end+1) = struct('id','B2', 'name','One cue, 6 items: error A1 (cue to chunk) minus A2 (cue to independent)', ...
    'unit','deg', 'family','secondary', 'predictedSign',-1, ...
    'data', @(M,TE,ep,E) deal(M.absErrDeg(M.cell=='A1' & ansd(M)), M.absErrDeg(M.cell=='A2' & ansd(M)), 'two'), ...
    'xLabel','A1', 'yLabel','A2');
T(end+1) = struct('id','B3', 'name','Two cues across sets: error A6 (I then C) minus A5 (C then I)', ...
    'unit','deg', 'family','secondary', 'predictedSign',-1, ...
    'data', @(M,TE,ep,E) deal(M.absErrDeg(M.cell=='A6' & ansd(M)), M.absErrDeg(M.cell=='A5' & ansd(M)), 'two'), ...
    'xLabel','A6', 'yLabel','A5');
T(end+1) = struct('id','B4', 'name','Load with a chunk item cued: error B1 (3 items) minus A1 (6 items)', ...
    'unit','deg', 'family','secondary', 'predictedSign',-1, ...
    'data', @(M,TE,ep,E) deal(M.absErrDeg(M.cell=='B1' & ansd(M)), M.absErrDeg(M.cell=='A1' & ansd(M)), 'two'), ...
    'xLabel','B1', 'yLabel','A1');
% --- display size x item type (ANALYSIS_PLAN section 1: chunk vs non-chunk vs combined, B1 vs A1).
% Added after the first readout. The hypothesis raised in discussion: the chunk is
% safe in long-term memory, so when working memory is loaded (6 items) looking is
% moved OFF the chunk and onto the independent items; with only the chunk on
% screen (3 items) there is no reason to. That predicts chunk-item looking rises
% more from 6 to 3 items than independent-item looking does: interaction > 0.
loadData = @(TE, k, chunkA, indepA) struct( ...
    'chunk3', TE.chunkAll(TE.meta.include & TE.meta.encodingType == 2, k), ...
    'chunk6', chunkA, ...
    'indep3', TE.indepAll(TE.meta.include & TE.meta.encodingType == 3, k), ...
    'indep6', indepA);
T(end+1) = struct('id','L1', 'name','Encoding: looking per chunk item (3 minus 6 items) minus per independent item (3 minus 6 items)', ...
    'unit','% per item', 'family','load', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(loadData(TE, e(ep,'encoding'), TE.chunkAll(six(TE), e(ep,'encoding')), TE.indepAll(six(TE), e(ep,'encoding'))), [], 'interaction'), ...
    'xLabel','', 'yLabel','');
T(end+1) = struct('id','L2', 'name','Retention: looking per chunk item (3 minus 6 items) minus per independent item (3 minus 6 items)', ...
    'unit','% per item', 'family','load', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(loadData(TE, e(ep,'retention'), TE.chunkAll(six(TE), e(ep,'retention')), TE.indepAll(six(TE), e(ep,'retention'))), [], 'interaction'), ...
    'xLabel','', 'yLabel','');
T(end+1) = struct('id','L3', 'name','Cue interval, set-mates of the cued item: chunk (3 minus 6 items) minus independent (3 minus 6 items)', ...
    'unit','% per item', 'family','load', 'predictedSign',0, ...
    'data', @(M,TE,ep,E) deal(struct( ...
        'chunk3', TE.mate(TE.meta.include & TE.meta.encodingType == 2, e(ep,'cueInterval')), ...
        'chunk6', TE.mate(cueC(TE), e(ep,'cueInterval')), ...
        'indep3', TE.mate(TE.meta.include & TE.meta.encodingType == 3, e(ep,'cueInterval')), ...
        'indep6', TE.mate(cueI(TE), e(ep,'cueInterval'))), [], 'interaction'), ...
    'xLabel','', 'yLabel','');
T(end+1) = struct('id','X1', 'name','Encoding, 6-item displays: looking per item at independent minus chunk items', ...
    'unit','% per item', 'family','exploratory', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(indepAll(TE, e(ep,'encoding')) - chunkAll(TE, e(ep,'encoding')), six(TE), 'oneMasked'), ...
    'xLabel','6-item trials', 'yLabel','');
T(end+1) = struct('id','X2', 'name','Retention, 6-item displays: looking per item at independent minus chunk items', ...
    'unit','% per item', 'family','exploratory', 'predictedSign',1, ...
    'data', @(M,TE,ep,E) deal(indepAll(TE, e(ep,'retention')) - chunkAll(TE, e(ep,'retention')), six(TE), 'oneMasked'), ...
    'xLabel','6-item trials', 'yLabel','');
end

function v = ifelse(c, a, b)
v = b; v(c) = a(c);
end

function X = cueDirEvents(E, epochIdx, TE)
% [trialIdx dirVertex] for microsaccades that start within 2 deg of the centre
% in the given epoch, on included trials.
ev = E.events;
q = ev.isMicro & ev.epoch == epochIdx & ev.onsetEcc <= 2 & TE.meta.include(ev.trialIdx);
X = [ev.trialIdx(q), ev.dirVertex(q)];
end

function r = cueDirTest(X, cueV, opt)
% Share of microsaccades pointing at the cued vertex (nearest of six), minus
% the 1/6 chance rate. Null: each trial's cued vertex replaced by a random one,
% so the direction structure within a trial is kept and only its link to the
% cue is broken. Bootstrap resamples trials.
tr = X(:,1); dv = X(:,2);
obs = 100 * mean(dv == cueV(tr)) - 100/6;
r.nX = size(X,1); r.nY = numel(unique(tr)); r.mX = obs + 100/6; r.mY = 100/6; r.eff = obs;
null = zeros(opt.nPerm,1);
for i = 1:opt.nPerm
    rv = randi(6, numel(cueV), 1);
    null(i) = 100 * mean(dv == rv(tr)) - 100/6;
end
r.p = (1 + sum(abs(null) >= abs(obs))) / (1 + opt.nPerm);
ut = unique(tr); b = zeros(opt.nBoot,1);
byTrial = accumarray(tr, dv == cueV(tr), [numel(cueV) 1]);
nByTrial = accumarray(tr, 1, [numel(cueV) 1]);
for i = 1:opt.nBoot
    k = ut(randi(numel(ut), numel(ut), 1));
    b(i) = 100 * sum(byTrial(k)) / sum(nByTrial(k)) - 100/6;
end
r.lo = prctile(b, 2.5); r.hi = prctile(b, 97.5);
end

function r = interactionTest(D, opt)
% (chunk3 - chunk6) - (indep3 - indep6), per item. The 6-item arrays may come
% from the same trials (encoding, retention: every 6-item trial shows both types)
% or from different ones (cue interval: chunk-cued vs independent-cued trials);
% same-trial arrays are resampled together. Bootstrap CI and bootstrap p.
f = @(a) a(~isnan(a));
paired = numel(D.chunk6) == numel(D.indep6);
c3 = f(D.chunk3); i3 = f(D.indep3);
if paired
    ok = ~isnan(D.chunk6) & ~isnan(D.indep6); c6 = D.chunk6(ok); i6 = D.indep6(ok);
else
    c6 = f(D.chunk6); i6 = f(D.indep6);
end
th = @(c3, c6, i3, i6) (mean(c3) - mean(c6)) - (mean(i3) - mean(i6));
r.eff = th(c3, c6, i3, i6);
r.cells = [mean(c3) mean(c6) mean(i3) mean(i6)];
r.nX = numel(c3) + numel(c6); r.nY = numel(i3) + numel(i6);
r.mX = mean(c3) - mean(c6); r.mY = mean(i3) - mean(i6);       % the two simple effects
b = zeros(opt.nBoot,1);
bs = @(v) v(randi(numel(v), numel(v), 1));
for k = 1:opt.nBoot
    if paired
        j = randi(numel(c6), numel(c6), 1);
        b(k) = th(bs(c3), c6(j), bs(i3), i6(j));
    else
        b(k) = th(bs(c3), bs(c6), bs(i3), bs(i6));
    end
end
r.lo = prctile(b, 2.5); r.hi = prctile(b, 97.5);
r.p = min(1, 2 * min(mean(b <= 0), mean(b >= 0)) + 1/opt.nBoot);
end

function r = twoSample(x, y, opt)
x = x(~isnan(x)); y = y(~isnan(y));
r.nX = numel(x); r.nY = numel(y); r.mX = mean(x); r.mY = mean(y);
r.eff = r.mX - r.mY;
z = [x; y]; nx = numel(x); nz = numel(z);
null = zeros(opt.nPerm,1);
for i = 1:opt.nPerm
    k = randperm(nz);
    null(i) = mean(z(k(1:nx))) - mean(z(k(nx+1:end)));
end
r.p = (1 + sum(abs(null) >= abs(r.eff))) / (1 + opt.nPerm);
b = zeros(opt.nBoot,1);
for i = 1:opt.nBoot
    b(i) = mean(x(randi(nx, nx, 1))) - mean(y(randi(numel(y), numel(y), 1)));
end
r.lo = prctile(b, 2.5); r.hi = prctile(b, 97.5);
end

function r = oneSample(x, opt)
x = x(~isnan(x)); n = numel(x);
r.nX = n; r.nY = NaN; r.mX = mean(x); r.mY = NaN; r.eff = r.mX;
null = zeros(opt.nPerm,1);
for i = 1:opt.nPerm
    null(i) = mean(x .* sign(rand(n,1) - 0.5));
end
r.p = (1 + sum(abs(null) >= abs(r.eff))) / (1 + opt.nPerm);
b = zeros(opt.nBoot,1);
for i = 1:opt.nBoot, b(i) = mean(x(randi(n, n, 1))); end
r.lo = prctile(b, 2.5); r.hi = prctile(b, 97.5);
end

function ph = holm(p)
[ps, o] = sort(p(:));
m = numel(ps);
adj = min(1, cummax((m - (1:m)' + 1) .* ps));
ph = nan(size(p)); ph(o) = adj;
end

function [mapG, lo, hi] = prevalence(k, n, alpha)
% Bayesian population prevalence (Ince, Paton, Kay & Schyns, 2021, eLife),
% uniform prior, within-participant sensitivity assumed 1. A participant tests
% significant with probability theta = alpha + gamma*(1 - alpha).
gam = linspace(0, 1, 10001)';
theta = alpha + gam * (1 - alpha);
post = theta.^k .* (1 - theta).^(n - k);
post = post / sum(post);
[~, im] = max(post); mapG = gam(im);
[ps, o] = sort(post, 'descend');
keep = o(1:find(cumsum(ps) >= 0.96, 1));
lo = min(gam(keep)); hi = max(gam(keep));
end
