function A = group_eyeagg(Es, section)
%GROUP_EYEAGG  Pool group_eye outputs into condition time courses, epoch
%              means and heatmaps for one report section.
%
%   Es = {E51, E61, E62};                  % group_eye outputs
%   A  = group_eyeagg(Es, 'oneCue')        % 'oneCue' | 'twoCue' | 'pairs'
%
% Averaging order everywhere: trials within a participant, then participants
% with equal weight. Error bands are the SEM across participants - with three
% participants they show between-person consistency, not precision.
%
% LOOKING IS SPLIT BY ITEM TYPE, NOT ONLY BY ROLE
% Participants look far more at the independent items than at the learned
% chunk during encoding and retention (plausibly because the chunk is safe in
% long-term memory), and gaze carries that into the cue interval. A "set-mates
% of the cued item" measure therefore compares chunk items after a chunk cue
% with independent items after an independent cue, and mostly measures that
% item-type difference rather than the cue. So uncued items are reported by
% TYPE (uncued chunk items / uncued independent items), and a cue's effect is
% read as the same items' looking under different cues: chunk items when the
% cue went into the chunk vs into the independent set, and likewise for
% independent items.
%
% All item measures are PER ITEM (a category's share of valid samples divided
% by the number of items in it), so categories of 1, 2 or 3 items compare.
%
% Microsaccade direction uses only microsaccades that START within
% dirMaxEccDeg of the centre. Direction relative to the hexagon means covert
% attention only when the eye is at the centre; a microsaccade made while
% fixating an item points wherever that item's neighbours are.

if nargin < 2, section = 'oneCue'; end
dirMaxEccDeg = 2;
nS = numel(Es);
E1 = Es{1};
for s = 2:nS
    assert(isequal(Es{s}.ep.start, E1.ep.start) && isequal(Es{s}.ep.dur, E1.ep.dur), ...
        'group_eyeagg:timeline', 'participant %s ran different epoch durations', Es{s}.subj);
end
[conds, panels] = sectionDefs(section);
nC = numel(conds); nb = numel(E1.tBin); nE = numel(E1.ep.name);

A.section = section; A.conds = conds; A.panels = panels;
A.tBin = E1.tBin; A.ep = E1.ep; A.binEpoch = E1.binEpoch;
A.subjs = cellfun(@(e) e.subj, Es, 'UniformOutput', false);
A.dirMaxEccDeg = dirMaxEccDeg;

meas = {'cued','chunkU','indepU','empty','centre','bias','pupil','microRate','saccRate'};
for m = meas
    A.tc.(m{1}) = nan(nS, nC, nb);
    A.tcSE.(m{1}) = nan(nS, nC, nb);     % SEM across trials, within participant
    A.epm.(m{1}) = nan(nS, nC, nE);
end
dirCats = {'cued','chunkU','indepU','empty'};
for m = dirCats, A.dir.(m{1}) = nan(nS, nC, nE); end
A.dir.nEvents = zeros(nS, nC, nE);
A.nTrials = zeros(nS, nC);
A.trial = cell(nS,1);

for s = 1:nS
    E = Es{s};
    TE = trialEpochs(E, dirMaxEccDeg);
    A.trial{s} = TE;
    TB = trialBins(E);
    meta = E.meta; ev = E.events; C = E.C;
    fs = 500;
    for c = 1:nC
        sel = ismember(cellstr(meta.cell), conds(c).cells) & meta.include;
        A.nTrials(s,c) = sum(sel);
        semT = @(X) std(X, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(X), 1));
        for m = {'cued','chunkU','indepU','empty','centre','bias'}
            A.tc.(m{1})(s,c,:) = mean(TB.(m{1})(sel,:), 1, 'omitnan');
            A.tcSE.(m{1})(s,c,:) = semT(TB.(m{1})(sel,:));
            A.epm.(m{1})(s,c,:) = mean(TE.(m{1})(sel,:), 1, 'omitnan');
        end
        ps = sel & meta.pupilOK;
        A.tc.pupil(s,c,:) = mean(TB.pupil(ps,:), 1, 'omitnan');
        A.tcSE.pupil(s,c,:) = semT(TB.pupil(ps,:));
        A.epm.pupil(s,c,:) = mean(TE.pupil(ps,:), 1, 'omitnan');

        % event rates: events per second of recorded time
        inSel = ismember(ev.trialIdx, find(sel));
        binOf = floor((ev.tau - E.edges(1)) / E.opt.binMs) + 1;
        cover = sum(double(C.coverN(sel,:)), 1) / fs;
        cover(cover == 0) = NaN;
        A.tc.microRate(s,c,:) = accumarray(binOf(inSel & ev.isMicro), 1, [nb 1])' ./ cover;
        A.tc.saccRate(s,c,:)  = accumarray(binOf(inSel & ~ev.isMicro), 1, [nb 1])' ./ cover;
        A.epm.microRate(s,c,:) = sum(TE.nMicro(sel,:),1) ./ sum(TE.coverSec(sel,:),1);
        A.epm.saccRate(s,c,:)  = sum(TE.nSacc(sel,:),1)  ./ sum(TE.coverSec(sel,:),1);

        % microsaccade direction (central onsets), pooled over the condition's trials
        cnt = reshape(sum(TE.dirCount(sel,:,:), 1), nE, 4);
        tot = sum(cnt, 2);
        A.dir.nEvents(s,c,:) = tot;
        nItems = reshape(mean(TE.dirItems(sel,:,:), 1, 'omitnan'), nE, 4);
        for k = 1:4
            A.dir.(dirCats{k})(s,c,:) = 100 * cnt(:,k) ./ tot ./ nItems(:,k);
        end
    end
end

A.heat = heatmaps(Es, conds);
end

% =======================================================================
function [conds, panels] = sectionDefs(section)
mk = @(name, short, cells, first, second, panel) struct('name', name, 'short', short, ...
    'cells', {cells}, 'first', first, 'second', second, 'panel', panel);
switch section
    case 'oneCue'
        panels = {'6-item display', '3-item display'};
        conds = [mk('6 items, cue to chunk item (A1)',       'A1: cue to C', {'A1'}, 'C', '', 1), ...
                 mk('6 items, cue to independent item (A2)', 'A2: cue to I', {'A2'}, 'I', '', 1), ...
                 mk('3 items, chunk display (B1)',           'B1: chunk',    {'B1'}, 'C', '', 2), ...
                 mk('3 items, independent display (C1)',     'C1: indep.',   {'C1'}, 'I', '', 2)];
    case 'twoCue'
        panels = {'6-item display', '3-item display'};
        conds = [mk('6 items, first cue to chunk item (A3, A5)',       '1st cue to C', {'A3','A5'}, 'C', '', 1), ...
                 mk('6 items, first cue to independent item (A4, A6)', '1st cue to I', {'A4','A6'}, 'I', '', 1), ...
                 mk('3 items, chunk display (B2)',                     'B2: chunk',    {'B2'},      'C', '', 2), ...
                 mk('3 items, independent display (C2)',               'C2: indep.',   {'C2'},      'I', '', 2)];
    case 'cue1six'
        panels = {'6-item display'};
        conds = [mk('first cue to a chunk item (A1, A3, A5)',       'cue to chunk item',       {'A1','A3','A5'}, 'C', '', 1), ...
                 mk('first cue to an independent item (A2, A4, A6)', 'cue to independent item', {'A2','A4','A6'}, 'I', '', 1)];
    case 'cue1all'
        panels = {'all displays'};
        conds = [mk('first cue to a chunk item', 'cue to chunk item', {'A1','A3','A5','B1','B2'}, 'C', '', 1), ...
                 mk('first cue to an independent item', 'cue to independent item', {'A2','A4','A6','C1','C2'}, 'I', '', 1)];
    case 'pairs'
        panels = {'6-item display'};
        conds = [mk('chunk -> chunk (A3)',             'C \rightarrow C', {'A3'}, 'C', 'C', 1), ...
                 mk('chunk -> independent (A5)',       'C \rightarrow I', {'A5'}, 'C', 'I', 1), ...
                 mk('independent -> chunk (A6)',       'I \rightarrow C', {'A6'}, 'I', 'C', 1), ...
                 mk('independent -> independent (A4)', 'I \rightarrow I', {'A4'}, 'I', 'I', 1)];
    otherwise
        error('group_eyeagg:section', 'unknown section %s', section);
end
end

function TB = trialBins(E)
% Trial x bin values, per item, split by item type.
C = E.C; meta = E.meta; n = height(meta); nb = numel(E.tBin);
validN = double(C.validN); validN(validN == 0) = NaN;
share = @(k) 100 * double(C.catN(:,:,k)) ./ validN;          % % of valid samples
nM = C.nMates(:,1); nO = C.nOther(:,1); nEm = C.nEmpty(:,1);
mate  = share(2) ./ nz(nM);
other = share(3) ./ nz(nO);
TB.cued   = share(1);
TB.empty  = share(4) ./ nz(nEm);
TB.centre = share(5);
refChunk = refIsChunk(E, E.binEpoch);                        % n x nb logical
TB.chunkU = nan(n, nb); TB.indepU = nan(n, nb);
TB.chunkU(refChunk)  = mate(refChunk);   TB.chunkU(~refChunk) = other(~refChunk);
TB.indepU(~refChunk) = mate(~refChunk);  TB.indepU(refChunk)  = other(refChunk);
bn = double(C.biasN); bn(bn == 0) = NaN; TB.bias = double(C.biasSum) ./ bn;
pn = double(C.pupN);  pn(pn == 0) = NaN; TB.pupil = double(C.pupSum) ./ pn;
end

function TE = trialEpochs(E, dirMaxEccDeg)
% Trial x epoch values for every trial - the unit the statistics resample.
C = E.C; meta = E.meta; n = height(meta); nE = numel(E.ep.name); be = E.binEpoch;
S = @(X) cell2mat(arrayfun(@(e) sum(double(X(:, be == e)), 2), 1:nE, 'UniformOutput', false));
validN = S(C.validN); validN(validN == 0) = NaN;
share = @(k) 100 * S(C.catN(:,:,k)) ./ validN;
nM = C.nMates(:,1); nO = C.nOther(:,1); nEm = C.nEmpty(:,1);
TE.mate  = share(2) ./ nz(nM);
TE.other = share(3) ./ nz(nO);
TE.cued  = share(1);
TE.empty = share(4) ./ nz(nEm);
TE.centre = share(5);
refChunk = refIsChunk(E, 1:nE);
TE.chunkU = nan(n, nE); TE.indepU = nan(n, nE);
TE.chunkU(refChunk)  = TE.mate(refChunk);   TE.chunkU(~refChunk) = TE.other(~refChunk);
TE.indepU(~refChunk) = TE.mate(~refChunk);  TE.indepU(refChunk)  = TE.other(refChunk);
bn = S(C.biasN); bn(bn == 0) = NaN;  TE.bias = S(C.biasSum) ./ bn;
pn = S(C.pupN);  pn(pn == 0) = NaN;  TE.pupil = S(C.pupSum) ./ pn;
TE.pupil(~meta.pupilOK, :) = NaN;
TE.coverSec = S(C.coverN) / 500;
% looking at each vertex, whatever it held, and per item over ALL items of a type
TE.vert = nan(n, nE, 6);
for v = 1:6, TE.vert(:,:,v) = 100 * S(C.vertN(:,:,v)) ./ validN; end
isC = permute(meta.vertType == 1, [1 3 2]); isI = permute(meta.vertType == 0, [1 3 2]);
isC = repmat(isC, 1, nE, 1); isI = repmat(isI, 1, nE, 1);
vc = TE.vert; vc(~isC) = NaN; TE.chunkAll = mean(vc, 3, 'omitnan');
vi = TE.vert; vi(~isI) = NaN; TE.indepAll = mean(vi, 3, 'omitnan');
ev = E.events;
TE.nMicro = accumarray([ev.trialIdx(ev.isMicro), ev.epoch(ev.isMicro)], 1, [n nE]);
TE.nSacc  = accumarray([ev.trialIdx(~ev.isMicro), ev.epoch(~ev.isMicro)], 1, [n nE]);

% microsaccade direction by item type: 1 cued, 2 uncued chunk, 3 uncued indep, 4 empty
central = ev.isMicro & ev.onsetEcc <= dirMaxEccDeg;
rc = refIsChunk(E, 1:nE);
evRefChunk = rc(sub2ind([n nE], ev.trialIdx, ev.epoch));
typ = ev.dirCat;
isMate = ev.dirCat == 2; isOther = ev.dirCat == 3;
typ(isMate  &  evRefChunk) = 2;  typ(isOther & ~evRefChunk) = 2;
typ(isMate  & ~evRefChunk) = 3;  typ(isOther &  evRefChunk) = 3;
TE.dirCount = zeros(n, nE, 4);
for k = 1:4
    q = central & typ == k;
    TE.dirCount(:,:,k) = accumarray([ev.trialIdx(q), ev.epoch(q)], 1, [n nE]);
end
% items per type (for per-item shares): cued 1; chunk/indep uncued depend on display
TE.dirItems = nan(n, nE, 4);
TE.dirItems(:,:,1) = 1;
mateN = repmat(nM, 1, nE); otherN = repmat(nO, 1, nE);
cU = nan(n,nE); iU = nan(n,nE);
cU(rc) = mateN(rc); cU(~rc) = otherN(~rc);
iU(~rc) = mateN(~rc); iU(rc) = otherN(rc);
cU(cU == 0) = NaN; iU(iU == 0) = NaN;
TE.dirItems(:,:,2) = cU; TE.dirItems(:,:,3) = iU;
TE.dirItems(:,:,4) = repmat(nz(nEm), 1, nE);
TE.meta = meta;
end

function rc = refIsChunk(E, epochIdx)
% Is the reference item (first cued up to the cue interval, probed after) a
% chunk item? Returns trials x numel(epochIdx).
m = E.meta;
refOf = E.ep.ref(epochIdx);
rc = false(height(m), numel(epochIdx));
rc(:, refOf == 1) = repmat(m.cue1IsChunk == 1, 1, sum(refOf == 1));
rc(:, refOf == 2) = repmat(m.probedIsChunk == 1, 1, sum(refOf == 2));
end

function v = nz(x)
v = double(x); v(v == 0) = NaN;
end

function Hm = heatmaps(Es, conds)
% Density in % of samples per deg^2, trial-weighted within a participant, then
% averaged over participants.
E1 = Es{1};
bin = E1.opt.heatBinDeg;
nh = numel(E1.heat.edges) - 1; nHE = numel(E1.heat.epochs);
Hm.map = zeros(numel(conds), nHE, nh, nh);
Hm.nTrials = zeros(numel(Es), numel(conds), nHE);
for c = 1:numel(conds)
    acc = zeros(nHE, nh, nh); nOK = zeros(nHE,1);
    for s = 1:numel(Es)
        H = Es{s}.heat;
        ci = ismember(H.cells, conds(c).cells);
        num = reshape(sum(H.sum(ci,:,:,:), 1), nHE, nh, nh);
        den = sum(H.nTrials(ci,:), 1);
        Hm.nTrials(s,c,:) = den;
        for h = 1:nHE
            if den(h) > 0
                acc(h,:,:) = acc(h,:,:) + num(h,:,:) / den(h);
                nOK(h) = nOK(h) + 1;
            end
        end
    end
    for h = 1:nHE
        Hm.map(c,h,:,:) = 100 * acc(h,:,:) / max(nOK(h),1) / bin^2;
    end
end
Hm.edges = E1.heat.edges; Hm.epochs = E1.heat.epochs; Hm.radiusDeg = E1.heat.radiusDeg;
end
