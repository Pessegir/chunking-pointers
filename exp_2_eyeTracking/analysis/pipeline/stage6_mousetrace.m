function MT = stage6_mousetrace(subj, opt)
%STAGE 6  Mouse trajectory measures from the continuous colour wheel.
%
% Every continuousWheel trial already saves the full cursor path -
% data_Colors{block,trial}.mouseTrace, columns
%     [t since response onset, x, y, hue under cursor]
% sampled once per redraw, so frame-locked (~236 Hz on the 240 Hz lab display).
% Nothing had ever read it.
%
% Why it is worth reading. The endpoint says WHICH colour was reported; the path
% says HOW it was arrived at. A confident retrieval goes more or less straight to
% one hue and commits. A search wanders, reverses, and hesitates near several
% candidates. Those look identical in the endpoint and completely different here,
% which makes this a second, independent read on the same trials the gaze
% analysis covers.
%
% The measure that speaks to the hypothesis is dwell near a CHUNK-MATE's hue: on
% a trial where a chunk item is probed, does the cursor linger near the hue of one
% of the other two chunk members on the way? That is the response-side analogue
% of looking at a non-cued chunk location - if cueing one member unpacks the set,
% the other members are active and available to be reported, and the hand may
% reveal it even when the final answer is right. It is reported against dwell on
% non-chunk items, which are also non-targets, so the geometry is matched.
%
% Note the cursor starts at screen centre, where polar angle is undefined, so
% the logged hue is meaningless until it leaves. Everything hue-based here is
% computed only from samples outside `centreFracR` of the wheel radius.

if nargin < 1, subj = '88'; end
if nargin < 2, opt = struct(); end
opt = setdefaults(opt, struct( ...
    'centreFracR',   0.25, ...  % fraction of wheel radius that counts as "at centre"
    'moveThreshPx',  5,    ...  % displacement that counts as having started to move
    'revThreshDeg',  8,    ...  % hue change that counts as a real direction change
    'nearDeg',       12,   ...  % how close to an item's hue counts as visiting it
    'dwellMs',       80));      % how long you must linger for it to count

P = paths_r0013(subj);
fprintf('=== STAGE 6: mouse trajectories, subject %s ===\n', P.subj);

S = load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj)));
B = S.B; M = B.main; cfg = B.cfg;
c = load(fullfile(P.dataDir, sprintf('sbj_%sColorMeta.mat', P.subj)));
DC = c.data_Colors;

n = height(M);
T = table();
T.trial = M.trial;  T.block = M.block;  T.cell = M.cell;
T.probedIsChunk = M.probedIsChunk;  T.cueCount = M.cueCount;
T.correct = M.correct;  T.absErrDeg = M.absErrDeg;  T.rt = M.rt;

vars = {'nSamples','tFirstMove','tLeaveCentre','pathLenPx','directness', ...
        'nReversals','commitMs','maxDevDeg','hueSweepDeg', ...
        'dwellMateMs','dwellNonChunkMs','nMates','nNonChunkItems', ...
        'mateDistDeg','nonChunkDistDeg','nearestOtherDeg'};
for v = vars, T.(v{1}) = nan(n,1); end

wheelR = [];
for i = 1:n
    s = DC{M.block(i), M.trial(i)};
    if isempty(s) || ~isfield(s,'mouseTrace') || size(s.mouseTrace,1) < 3, continue; end
    tr = s.mouseTrace;
    t = tr(:,1); x = tr(:,2); y = tr(:,3); hue = tr(:,4);

    if isempty(wheelR)
        % Recover the wheel radius from the data: the cursor's furthest excursion
        % is a good proxy, and it only sets the centre exclusion zone.
        wheelR = prctile(hypot(x - x(1), y - y(1)), 95);
    end

    T.nSamples(i) = numel(t);
    d = hypot(x - x(1), y - y(1));

    k = find(d > opt.moveThreshPx, 1);
    if ~isempty(k), T.tFirstMove(i) = t(k); end

    onWheel = d > opt.centreFracR * wheelR;
    kw = find(onWheel, 1);
    if ~isempty(kw), T.tLeaveCentre(i) = t(kw); end

    % --- path geometry, in screen space (hue is undefined near the centre)
    step = hypot(diff(x), diff(y));
    T.pathLenPx(i) = sum(step);
    direct = hypot(x(end) - x(1), y(end) - y(1));
    if T.pathLenPx(i) > 0
        T.directness(i) = direct / T.pathLenPx(i);   % 1 = straight, ->0 = wandering
    end

    if sum(onWheel) < 3, continue; end
    tw = t(onWheel); hw = hue(onWheel);
    finalHue = hw(end);

    % --- hue-space wandering
    dh = wrap180(diff(hw));
    T.hueSweepDeg(i) = sum(abs(dh));
    T.maxDevDeg(i)   = max(abs(wrap180(hw - finalHue)));

    % Direction reversals, ignoring jitter below revThreshDeg
    big = dh(abs(dh) >= 1);                       % drop sub-degree noise
    if numel(big) > 1
        sg = sign(big);
        flips = find(diff(sg) ~= 0);
        % a flip only counts if the excursion after it is big enough
        keep = false(size(flips));
        for j = 1:numel(flips)
            seg = big(flips(j)+1 : min(numel(big), flips(j)+20));
            keep(j) = abs(sum(seg)) >= opt.revThreshDeg;
        end
        T.nReversals(i) = sum(keep);
        if any(keep)
            lastIdx = flips(find(keep, 1, 'last'));
            frac = min(1, lastIdx / max(1, numel(dh)));
            T.commitMs(i) = (tw(end) - tw(1 + round(frac*(numel(tw)-1)))) * 1000;
        else
            T.commitMs(i) = (tw(end) - tw(1)) * 1000;
        end
    end

    % --- dwell near NON-target item hues
    %
    % NOT a boolean "did it visit one". The palette is 12 hues 30 deg apart, so
    % with six items on screen a +/-30 deg window covers the whole wheel and
    % "visited some item" is guaranteed by geometry rather than by memory - the
    % first version of this measure returned 70% and was measuring nothing.
    %
    % Instead: dwell TIME near each category of non-target item, normalised per
    % item, with the mean angular distance from the target recorded alongside.
    % The contrast that matters is chunk-mate vs non-chunk item - both are
    % non-target, so the geometry is matched - and the distance covariate is
    % there because hues nearer the target are transited more just by being on
    % the way.
    v = M.itemVertices(i,:); pidx = M.itemPoolIdx(i,:);
    ok = ~isnan(v);
    v = v(ok); pidx = pidx(ok);
    itemHue = cfg.poolHueTrue(pidx);
    isTarget = (v == M.probedVertex(i));
    targetHue = M.targetHueTrueDeg(i);
    mates = chunkMateVerts(M(i,:), cfg);

    dtSample = median(diff(tw));
    tailSamp = max(2, round((opt.dwellMs/1000) / max(dtSample, eps)));

    dwellMate = 0; dwellNon = 0; nMate = 0; nNon = 0;
    distMate = []; distNon = []; nearest = NaN;
    for j = 1:numel(v)
        if isTarget(j), continue; end
        near = abs(wrap180(hw - itemHue(j))) <= opt.nearDeg;
        near(max(1,end-tailSamp):end) = false;   % the endpoint is not a visit
        ms = sum(near) * dtSample * 1000;
        dItem = abs(wrap180(itemHue(j) - targetHue));
        if ismember(v(j), mates)
            dwellMate = dwellMate + ms; nMate = nMate + 1; distMate(end+1) = dItem; %#ok<AGROW>
        else
            dwellNon = dwellNon + ms; nNon = nNon + 1; distNon(end+1) = dItem; %#ok<AGROW>
        end
        nearest = min([nearest, min(abs(wrap180(hw - itemHue(j))))]);
    end
    T.dwellMateMs(i)     = dwellMate;
    T.dwellNonChunkMs(i) = dwellNon;
    T.nMates(i)          = nMate;
    T.nNonChunkItems(i)  = nNon;
    T.mateDistDeg(i)     = mean(distMate);
    T.nonChunkDistDeg(i) = mean(distNon);
    T.nearestOtherDeg(i) = nearest;
end

MT.perTrial = T;
MT.opt = opt;
MT.wheelRadiusPx = wheelR;

got = ~isnan(T.nSamples);
fprintf('  traces on %d/%d trials, median %d samples (%.0f Hz)\n', ...
    sum(got), n, round(median(T.nSamples(got))), ...
    median(T.nSamples(got) ./ T.rt(got)));
fprintf('  time to first movement   median %.2f s of a %.2f s response\n', ...
    median(T.tFirstMove,'omitnan'), median(T.rt,'omitnan'));
fprintf('  directness               median %.2f (1 = straight to the answer)\n', ...
    median(T.directness,'omitnan'));
fprintf('  direction reversals      median %.0f, mean %.2f\n', ...
    median(T.nReversals,'omitnan'), mean(T.nReversals,'omitnan'));
fprintf('\n  dwell near non-target item hues (+/-%g deg, per item, endpoint excluded):\n', ...
    opt.nearDeg);
ch = T.probedIsChunk == 1 & T.nMates > 0 & T.nNonChunkItems > 0;
if any(ch)
    pm = T.dwellMateMs(ch) ./ T.nMates(ch);
    pn = T.dwellNonChunkMs(ch) ./ T.nNonChunkItems(ch);
    % Means, not medians: most trials go fairly directly and dwell nowhere, so
    % the median is 0 for both and tells you nothing. The signal, if any, is in
    % the minority of trials that do linger.
    fprintf('    chunk-probed trials (n=%d):\n', sum(ch));
    fprintf('      per chunk-mate      mean %5.1f ms, any dwell on %2.0f%% of trials  (%.0f deg from target)\n', ...
        mean(pm,'omitnan'), 100*mean(pm > 0), mean(T.mateDistDeg(ch),'omitnan'));
    fprintf('      per non-chunk item  mean %5.1f ms, any dwell on %2.0f%% of trials  (%.0f deg from target)\n', ...
        mean(pn,'omitnan'), 100*mean(pn > 0), mean(T.nonChunkDistDeg(ch),'omitnan'));
    fprintf('    -> the pointer prediction is MORE on chunk-mates, at matched distance.\n');
    fprintf('       Check the two distances above are comparable before reading anything\n');
    fprintf('       into the difference; hues nearer the target are transited anyway.\n');
else
    fprintf('    no trials with both a chunk-mate and a non-chunk item on screen\n');
end

save(fullfile(P.resDir, sprintf('mousetrace_sbj%s.mat', P.subj)), 'MT');
fprintf('  saved mousetrace_sbj%s.mat\n', P.subj);
end

% =======================================================================
function y = wrap180(x)
y = mod(x + 180, 360) - 180;
end

function m = chunkMateVerts(row, cfg)
% Vertices of the same learned chunk as the probed item, excluding it.
m = [];
if isnan(row.probedVertex) || row.probedIsChunk ~= 1, return; end
for k = 1:size(cfg.ChunkCornerSet,1)
    if any(cfg.ChunkCornerSet(k,:) == row.probedVertex)
        m = setdiff(cfg.ChunkCornerSet(k,:), row.probedVertex);
        return
    end
end
end

function L = longestRun(v)
v = v(:)';
if ~any(v), L = 0; return; end
d = diff([0 v 0]);
L = max(find(d == -1) - find(d == 1));
end

function o = setdefaults(o, d)
f = fieldnames(d);
for i = 1:numel(f)
    if ~isfield(o, f{i}), o.(f{i}) = d.(f{i}); end
end
end
