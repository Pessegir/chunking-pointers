function MS = stage5_microsacc(subj, opt)
% STAGE 5  Microsaccade detection and direction analysis.
%
% Why this stage exists: this participant held fixation for ~97% of the cue
% interval, so the overt "looking at nothing" measure has almost no events to
% count. Microsaccade DIRECTION is the standard index of covert attention
% under held fixation, and it asks the same question of the same data - does
% attention go to the cued location, and on chunk trials does it also visit
% the other members of the chunk?
%
% Detection follows Engbert & Kliegl (2003):
%   velocity from a 5-sample moving average
%   per-trial median-based SD threshold, lambda * sigma
%   minimum duration, and (here) binocular overlap
%
% Binocular confirmation matters: monocular detection at 500 Hz picks up
% noise, and this recording has both eyes.

if nargin < 1, subj = '88'; end
if nargin < 2, opt = struct(); end
opt = setdefaults(opt, struct( ...
    'lambda',     6, ...      % velocity threshold in median-based SDs
    'minDurMs',   6, ...      % Engbert & Kliegl minimum
    'maxAmpDeg',  1.0, ...    % above this it is a saccade, not a microsaccade
    'minIsiMs',   20, ...     % merge events closer than this
    'binocular',  true, ...
    'rateBinMs',  50));

P = paths_r0013(subj);
fprintf('=== STAGE 5: microsaccades, subject %s ===\n', P.subj);
S = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)));
T = S.T; g = T.geom; tr = T.main;
fs = T.hdr.sampleRate;
n = numel(tr);

all = struct('trial',{},'t',{},'dur',{},'ampDeg',{},'dirDeg',{},'pvel',{}, ...
    'relCue1',{},'relCue2',{},'relEnc',{},'window',{}, ...
    'towardProbedDeg',{},'towardMateDeg',{},'cell',{});
k = 0;
perTrial = table();
perTrial.trial = [tr.trial]';
perTrial.cell  = categorical({tr.cell}');
perTrial.cueCount = [tr.cueCount]';
perTrial.probedIsChunk = [tr.probedIsChunk]';
perTrial.correct = [tr.correct]';
perTrial.nMS = zeros(n,1);
perTrial.rateHz = nan(n,1);

for i = 1:n
    a = tr(i);
    ev = detectMS(a, fs, g, opt);
    perTrial.nMS(i) = numel(ev.t);
    dur = (a.ev.trialEnd - a.ev.trialStart)/1000;
    perTrial.rateHz(i) = numel(ev.t) / max(dur, eps);

    % direction of the probed vertex from screen centre
    pv = a.probedVertex;
    if ~isnan(pv)
        vprobe = atan2d(g.vertex(pv,2) - g.center(2), g.vertex(pv,1) - g.center(1));
    else
        vprobe = NaN;
    end
    mates = chunkMatesOf(a, g);
    vmate = arrayfun(@(v) atan2d(g.vertex(v,2)-g.center(2), g.vertex(v,1)-g.center(1)), mates);

    for j = 1:numel(ev.t)
        k = k + 1;
        all(k).trial  = a.trial;
        all(k).t      = ev.t(j);
        all(k).dur    = ev.dur(j);
        all(k).ampDeg = ev.amp(j);
        all(k).dirDeg = ev.dir(j);
        all(k).pvel   = ev.pvel(j);
        all(k).relEnc  = ev.t(j) - a.ev.encoding;
        all(k).relCue1 = ev.t(j) - a.ev.cue1;
        all(k).relCue2 = ev.t(j) - a.ev.cue2;
        all(k).cell    = a.cell;
        all(k).window  = whichWindow(ev.t(j), a);
        all(k).towardProbedDeg = angDiff(ev.dir(j), vprobe);
        if isempty(vmate)
            all(k).towardMateDeg = NaN;
        else
            d = arrayfun(@(v) abs(angDiff(ev.dir(j), v)), vmate);
            all(k).towardMateDeg = min(d);
        end
    end
end

MS.events = struct2table(all);
MS.perTrial = perTrial;
MS.opt = opt; MS.fs = fs;

fprintf('  %d microsaccades, %.2f per trial, mean rate %.2f Hz\n', ...
    height(MS.events), mean(perTrial.nMS), mean(perTrial.rateHz,'omitnan'));
fprintf('  median amplitude %.2f deg, median duration %.0f ms\n', ...
    median(MS.events.ampDeg), median(MS.events.dur));

% ---- the covert-attention test: are microsaccades biased toward the cue?
E = MS.events;
inCueInt = strcmp(E.window, 'cueInterval');
d = E.towardProbedDeg(inCueInt);
d = d(~isnan(d));
if ~isempty(d)
    towardN = sum(abs(d) < 90); awayN = sum(abs(d) >= 90);
    p = binocdf(min(towardN,awayN), towardN+awayN, 0.5) * 2;
    fprintf('  cue interval: %d microsaccades, %d toward vs %d away from probed vertex (p=%.3g)\n', ...
        numel(d), towardN, awayN, p);
    MS.cueIntervalBias = struct('toward', towardN, 'away', awayN, 'p', p, ...
        'meanAbsDev', mean(abs(d)));
else
    MS.cueIntervalBias = struct('toward',0,'away',0,'p',NaN,'meanAbsDev',NaN);
end

% ---- rate time course around cue 1 (inhibition + rebound)
edges = -400:opt.rateBinMs:800;
r = histcounts(E.relCue1(~isnan(E.relCue1)), edges) / n / (opt.rateBinMs/1000);
MS.rateT = edges(1:end-1) + opt.rateBinMs/2;
MS.rateCue1 = r;

save(fullfile(P.resDir, sprintf('microsacc_sbj%s.mat', P.subj)), 'MS');
fprintf('  saved microsacc_sbj%s.mat\n', P.subj);
end

% =======================================================================
function ev = detectMS(a, fs, g, opt)
ev = struct('t',[],'dur',[],'amp',[],'dir',[],'pvel',[]);
cand = cell(1,2);
eyes = {[a.xL a.yL], [a.xR a.yR]};
for e = 1:2
    xy = eyes{e};
    if all(isnan(xy(:,1))), continue; end
    cand{e} = detectOneEye(xy, fs, g, opt);
end
if opt.binocular && ~isempty(cand{1}) && ~isempty(cand{2})
    keep = overlapping(cand{1}, cand{2});
    C = cand{1}(keep,:);
elseif ~isempty(cand{1})
    C = cand{1};
elseif ~isempty(cand{2})
    C = cand{2};
else
    return
end
if isempty(C), return; end

for j = 1:size(C,1)
    i0 = C(j,1); i1 = C(j,2);
    x = a.x(i0:i1); y = a.y(i0:i1);
    if all(isnan(x)), continue; end
    dx = (x(end) - x(1)) / g.pxPerDeg;
    dy = (y(end) - y(1)) / g.pxPerDeg;
    amp = hypot(dx, dy);
    if amp > opt.maxAmpDeg || amp < 0.03, continue; end
    ev.t(end+1,1)    = a.t(i0);
    ev.dur(end+1,1)  = a.t(i1) - a.t(i0);
    ev.amp(end+1,1)  = amp;
    ev.dir(end+1,1)  = atan2d(dy, dx);
    ev.pvel(end+1,1) = C(j,3);
end
end

function C = detectOneEye(xy, fs, g, opt)
% Engbert & Kliegl velocity detection. Returns [startIdx endIdx peakVel].
C = zeros(0,3);
x = xy(:,1) / g.pxPerDeg; y = xy(:,2) / g.pxPerDeg;   % degrees
n = numel(x);
if n < 10, return; end
dt = 1/fs;
vx = nan(n,1); vy = nan(n,1);
i = 3:n-2;
vx(i) = (x(i+2) + x(i+1) - x(i-1) - x(i-2)) / (6*dt);
vy(i) = (y(i+2) + y(i+1) - y(i-1) - y(i-2)) / (6*dt);

sx = medSD(vx); sy = medSD(vy);
if ~(sx > 0 && sy > 0), return; end
ex = opt.lambda * sx; ey = opt.lambda * sy;
test = (vx/ex).^2 + (vy/ey).^2 > 1;
test(isnan(test)) = false;

minSamp = max(2, round(opt.minDurMs/1000 * fs));
d = diff([false; test(:); false]);
s = find(d == 1); e = find(d == -1) - 1;
long = (e - s + 1) >= minSamp;
s = s(long); e = e(long);
if isempty(s), return; end

% merge events separated by less than minIsiMs
minGap = round(opt.minIsiMs/1000 * fs);
keep = true(numel(s),1);
for j = 2:numel(s)
    if s(j) - e(j-1) < minGap
        e(j-1) = e(j); keep(j) = false;
        s(j) = s(j-1); e(j-1) = e(j);
    end
end
s = s(keep); e = e(keep);
pv = arrayfun(@(a_,b_) max(hypot(vx(a_:b_), vy(a_:b_))), s, e);
C = [s(:) e(:) pv(:)];
end

function s = medSD(v)
v = v(~isnan(v));
if numel(v) < 10, s = 0; return; end
s = sqrt(median(v.^2) - median(v)^2);
if ~isreal(s) || isnan(s), s = 0; end
end

function keep = overlapping(A, B)
keep = false(size(A,1),1);
for i = 1:size(A,1)
    keep(i) = any(B(:,1) <= A(i,2) & B(:,2) >= A(i,1));
end
end

function w = whichWindow(t, a)
e = a.ev;
if     t >= e.encoding  && t < e.retention, w = 'encoding';
elseif t >= e.retention && t < e.cue1,      w = 'retention';
elseif t >= e.cue1      && t < e.cueInt,    w = 'cue1';
elseif t >= e.cueInt    && t < nanmin(e.cue2, e.preResp), w = 'cueInterval';
elseif ~isnan(e.cue2) && t >= e.cue2 && t < e.preResp, w = 'cue2';
elseif t >= e.response  && t < e.feedback,  w = 'response';
elseif t >= e.iti,                          w = 'iti';
else,                                       w = 'other';
end
end

function m = chunkMatesOf(a, g)
m = [];
if isnan(a.probedVertex) || a.probedIsChunk ~= 1, return; end
for k = 1:size(g.chunkCorners,1)
    if any(g.chunkCorners(k,:) == a.probedVertex)
        m = setdiff(g.chunkCorners(k,:), a.probedVertex);
        m = intersect(m, a.itemVertices(:)');
        return
    end
end
end

function d = angDiff(a, b)
d = mod(a - b + 180, 360) - 180;
end

function v = nanmin(a, b)
if isnan(a), v = b; elseif isnan(b), v = a; else, v = min(a,b); end
end

function o = setdefaults(o, d)
f = fieldnames(d);
for i = 1:numel(f)
    if ~isfield(o, f{i}), o.(f{i}) = d.(f{i}); end
end
end
