function T = stage3_trials(subj)
% STAGE 3  Segment the EDF into trials, attach geometry and AOIs, and score
%          data quality. Produces the structure every gaze/pupil measure
%          is computed from.
%
% T.geom    hexagon centre/radius, the six vertex positions, AOI radius
% T.main    struct array, one per main-phase trial
% T.learn   struct array, one per learning-phase trial
% T.qual    per-trial quality table
% T.msgLoss message-loss accounting
%
% Trial numbering in the EDF collides between phases (practice restarts at 1),
% so trials are tagged by the PRACTICE / BLOCK marker that precedes TRIAL_START
% rather than by the number alone.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
fprintf('=== STAGE 3: build trials, subject %s ===\n', P.subj);

Bfile = fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj));
assert(exist(Bfile,'file')==2, 'stage3:noBehaviour', 'Run stage2_behaviour first.');
S = load(Bfile); B = S.B;

% ------------------------------------------------------------------ main
load(P.matMain, 'edf');
T.geom = readGeometry(edf, B.cfg);
T.hdr  = edf.hdr;

% Event measures (fixations, saccades, blinks) are counted on ONE eye so a
% count means what it says; gaze position and pupil are binocular averages.
T.geom.primaryEye = pickEye(edf);
fprintf('  binocular recording; primary eye for event counts: %s\n', ...
    subsref({'LEFT','RIGHT'}, substruct('{}', {T.geom.primaryEye})));

seg = segmentTrials(edf);
isMain = strcmp({seg.phase}, 'main');
segMain = seg(isMain);
fprintf('  %d practice + %d main trial segments in the EDF\n', ...
    sum(~isMain), sum(isMain));

% Join EDF segments to behavioural rows on trial number.
M = B.main;
[tf, loc] = ismember(M.trial, [segMain.trialNo]);
fprintf('  %d of %d behavioural trials matched an EDF segment\n', sum(tf), height(M));

trials = struct([]);
k = 0;
for i = 1:height(M)
    if ~tf(i), continue; end
    k = k + 1;
    s = segMain(loc(i));
    tr = buildTrial(edf, s, M(i,:), T.geom);
    tr.phase = 'main';
    if k == 1, trials = tr; else, trials(k) = tr; end %#ok<AGROW>
end
T.main = trials;

% -------------------------------------------------------------- learning
edfM = edf; clear edf
load(P.matLearn, 'edf');
segL = segmentTrials(edf);
L = B.learn;
[tfL, locL] = ismember(L.trial, [segL.trialNo]);
ltr = struct([]);
k = 0;
for i = 1:height(L)
    if ~tfL(i), continue; end
    k = k + 1;
    s = segL(locL(i));
    t = buildTrialLearn(edf, s, L(i,:), T.geom);
    if k == 1, ltr = t; else, ltr(k) = t; end %#ok<AGROW>
end
T.learn = ltr;
fprintf('  %d of %d learning trials matched an EDF segment\n', sum(tfL), height(L));

% ---------------------------------------------------------- message loss
T.msgLoss = lossAccounting(edfM, segMain);
fprintf('  message loss: %d messages across %d bursts (%.1f%% of main trials affected)\n', ...
    T.msgLoss.totalLost, T.msgLoss.nBursts, 100*T.msgLoss.fracTrialsAffected);

% -------------------------------------------------------------- quality
T.qual = qualityTable(T.main, T.geom);
q = T.qual;
fprintf('  gaze quality (main): median valid samples %.1f%%, %d trials < 80%% valid\n', ...
    median(q.pctValid), sum(q.pctValid < 80));
fprintf('  blinks: %.2f per trial, median duration %.0f ms\n', ...
    mean(q.nBlink), median(q.medBlinkDur(~isnan(q.medBlinkDur))));
fprintf('  baseline fixation offset: median %.2f deg, %d trials > 2 deg\n', ...
    median(q.baselineOffsetDeg, 'omitnan'), sum(q.baselineOffsetDeg > 2));

T.cfg = B.cfg;
save(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)), 'T', '-v7.3');
fprintf('  saved trials_sbj%s.mat\n', P.subj);
end

% =======================================================================
function g = readGeometry(edf, cfg)
% Hexagon geometry straight out of the EDF - never assumed, because
% rotationOffset is per participant.
g.center = getNums(edf, 'HEX_CENTER', 2);
g.radius = getNums(edf, 'HEX_RADIUS', 1);
g.vertex = nan(6,2);
hit = find(startsWith(edf.msg.text, 'VERTEX_POS'));
for i = 1:numel(hit)
    v = sscanf(edf.msg.text{hit(i)}(11:end), '%f')';
    if numel(v) == 3, g.vertex(v(1),:) = v(2:3); end
end
g.rotationOffset = getNums(edf, 'ROTATION_OFFSET', 1);
g.chunkCorners = nan(2,3);
hit = find(startsWith(edf.msg.text, 'CHUNK_CORNERS'));
for i = 1:numel(hit)
    v = sscanf(edf.msg.text{hit(i)}(14:end), '%f')';
    if numel(v) == 4, g.chunkCorners(v(1),:) = v(2:4); end
end
g.displayCoords = edf.hdr.displayCoords;

% px/deg. Two sources disagree - keep both and be explicit about which is used.
g.pxPerDeg_screenCal = cfg.p.screenCal.pxPerDeg;      % credit-card calibration, 65 cm
g.pxPerDeg_tracker   = median(edf.samp.xres, 'omitnan');  % Host PC physical.ini
g.pxPerDeg = g.pxPerDeg_screenCal;                    % stimuli were sized with this
g.aoiRadiusDeg = 1.5;                                 % ANALYSIS_PLAN section 4
g.aoiRadiusPx  = g.aoiRadiusDeg * g.pxPerDeg;
g.itemRadiusPx = 75.01/2;                             % dotSizePix/2 from the workspace

% Sanity: AOIs must not overlap. Adjacent vertices are `radius` apart.
g.minVertexSep = min(pdistSelf(g.vertex));
g.aoiOverlap = 2*g.aoiRadiusPx > g.minVertexSep;
end

function d = pdistSelf(V)
n = size(V,1); d = [];
for i = 1:n-1
    for j = i+1:n
        d(end+1) = hypot(V(i,1)-V(j,1), V(i,2)-V(j,2)); %#ok<AGROW>
    end
end
end

function v = getNums(edf, prefix, n)
i = find(startsWith(edf.msg.text, prefix), 1);
v = nan(1,n);
if isempty(i), return; end
x = sscanf(edf.msg.text{i}(numel(prefix)+1:end), '%f')';
v(1:min(n,numel(x))) = x(1:min(n,numel(x)));
end

% -----------------------------------------------------------------------
function seg = segmentTrials(edf)
% One entry per TRIAL_START, tagged main/practice, with the message index
% range that belongs to it.
txt = edf.msg.text; tm = edf.msg.time;
iStart = find(startsWith(txt, 'TRIAL_START'));
iEnd   = find(startsWith(txt, 'TRIAL_END'));
iPrac  = find(startsWith(txt, 'PRACTICE'));
iBlock = find(startsWith(txt, 'BLOCK ') | startsWith(txt, 'BLOCK_START'));

seg = struct('trialNo', {}, 'phase', {}, 'block', {}, 'i0', {}, 'i1', {}, ...
    't0', {}, 't1', {});
for k = 1:numel(iStart)
    a = iStart(k);
    b = iEnd(find(iEnd > a, 1));
    if isempty(b)
        if k < numel(iStart), b = iStart(k+1) - 1; else, b = numel(txt); end
    end
    % phase: whichever of PRACTICE / BLOCK last preceded this TRIAL_START
    lastP = max([0; iPrac(iPrac < a)]);
    lastB = max([0; iBlock(iBlock < a)]);
    if lastP > lastB
        ph = 'practice'; bk = 0;
    else
        % The learning phase logs neither marker; treat it as a single block.
        ph = 'main';
        bk = NaN;
        if lastB > 0
            v = sscanf(txt{lastB}, 'BLOCK %f');
            if ~isempty(v), bk = v; end
        end
    end
    seg(end+1) = struct('trialNo', sscanf(txt{a}, 'TRIAL_START %f'), ...
        'phase', ph, 'block', bk, 'i0', a, 'i1', b, ...
        't0', tm(a), 't1', tm(b)); %#ok<AGROW>
end
end

% -----------------------------------------------------------------------
function tr = buildTrial(edf, s, row, g)
txt = edf.msg.text(s.i0:s.i1);
tm  = edf.msg.time(s.i0:s.i1);

tr.trial   = s.trialNo;
tr.block   = s.block;
tr.cell    = char(row.cell);
tr.encodingType = row.encodingType;
tr.cueCount     = row.cueCount;
tr.transitionType = row.transitionType;
tr.chunkID      = row.chunkID;
tr.correct      = row.correct;
tr.rt           = row.rt;
tr.hueErrorDeg  = row.hueErrorDeg;
tr.absErrDeg    = abs(row.hueErrorDeg);
tr.firstCueVertex  = row.firstCueVertex;
tr.secondCueVertex = row.secondCueVertex;
tr.probedVertex    = row.probedVertex;
tr.probedIsChunk   = row.probedIsChunk;
tr.itemVertices = row.itemVertices(~isnan(row.itemVertices));
tr.itemIsChunk  = row.itemIsChunk(~isnan(row.itemIsChunk));
tr.itemPoolIdx  = row.itemPoolIdx(~isnan(row.itemPoolIdx));
tr.lumEncoding  = row.lumEncoding;
tr.lumRetention = row.lumRetention;
tr.lumDelta     = row.lumDelta;

% --- event times on the EDF clock
tr.ev = struct();
tr.ev.trialStart = s.t0;
tr.ev.trialfix   = firstTime(txt, tm, 'TRIALFIX_ONSET');
tr.ev.encoding   = firstTime(txt, tm, 'ENCODING_ONSET');
tr.ev.retention  = firstTime(txt, tm, 'RETENTION_ONSET');
tr.ev.cue1       = firstTime(txt, tm, 'FIRSTCUE_ONSET');
tr.ev.cueInt     = firstTime(txt, tm, 'CUEINTERVAL_ONSET');
tr.ev.cue2       = firstTime(txt, tm, 'SECONDCUE_ONSET');
tr.ev.preResp    = firstTime(txt, tm, 'PRERESPONSE_ISI_ONSET');
tr.ev.response   = firstTime(txt, tm, 'RESPONSE_ONSET');
tr.ev.feedback   = firstTime(txt, tm, 'FEEDBACK_ONSET');
tr.ev.iti        = firstTime(txt, tm, 'ITI_ONSET');
tr.ev.baseline   = firstTime(txt, tm, 'BASELINE_WINDOW_START');
tr.ev.trialEnd   = s.t1;
tr.secondCueSkipped = any(startsWith(txt, 'SECONDCUE_SKIPPED'));

% cue screen positions, logged with the (never-lost) timing markers
tr.cue1Pos = firstVec(txt, 'FIRSTCUE_ONSET', 2);
tr.cue2Pos = firstVec(txt, 'SECONDCUE_ONSET', 2);

tr.nMsgLost = sumLost(txt);

% --- samples for the whole trial
tr = attachSamples(tr, edf, g);
end

function tr = buildTrialLearn(edf, s, row, g)
txt = edf.msg.text(s.i0:s.i1);
tm  = edf.msg.time(s.i0:s.i1);
tr.trial   = s.trialNo;
tr.chunkID = row.chunkID;
tr.correct = row.correct;
tr.rt      = row.rt;
tr.encodingShown = row.encodingShown;
tr.ev = struct();
tr.ev.trialStart = s.t0;
tr.ev.encoding   = firstTime(txt, tm, 'ENCODING_ONSET');
tr.ev.retention  = firstTime(txt, tm, 'RETENTION_ONSET');
tr.ev.cue1       = firstTime(txt, tm, 'CUE_ONSET');
tr.ev.response   = firstTime(txt, tm, 'RESPONSE_ONSET');
tr.ev.feedback   = firstTime(txt, tm, 'FEEDBACK_ONSET');
tr.ev.iti        = firstTime(txt, tm, 'ITI_ONSET');
tr.ev.trialEnd   = s.t1;
tr.nMsgLost = sumLost(txt);
tr = attachSamples(tr, edf, g);
end

function tr = attachSamples(tr, edf, g)
t0 = tr.ev.trialStart; t1 = tr.ev.trialEnd;
sel = edf.samp.t >= t0 & edf.samp.t <= t1;
tr.t  = edf.samp.t(sel);

xL = edf.samp.xL(sel); yL = edf.samp.yL(sel); pL = edf.samp.pL(sel);
xR = edf.samp.xR(sel); yR = edf.samp.yR(sel); pR = edf.samp.pR(sel);

% Off-screen values are track loss even when not NaN.
lim = g.displayCoords;
bad = @(x,y) isnan(x) | isnan(y) | x < lim(1)-100 | x > lim(3)+100 | ...
             y < lim(2)-100 | y > lim(4)+100;
xL(bad(xL,yL)) = NaN; yL(bad(xL,yL)) = NaN;
xR(bad(xR,yR)) = NaN; yR(bad(xR,yR)) = NaN;
pL(pL <= 0) = NaN; pR(pR <= 0) = NaN;

% Binocular average where both eyes are present, single eye otherwise.
tr.x = meanNaN([xL, xR]);
tr.y = meanNaN([yL, yR]);
tr.p = meanNaN([pL, pR]);
tr.xL = xL; tr.yL = yL; tr.pL = pL;
tr.xR = xR; tr.yR = yR; tr.pR = pR;
tr.valid = ~isnan(tr.x) & ~isnan(tr.y);

% Fixations / saccades / blinks falling inside the trial, primary eye only.
tr.fix   = subEvents(edf.fix,   t0, t1, g.primaryEye);
tr.sacc  = subEvents(edf.sacc,  t0, t1, g.primaryEye);
tr.blink = subEvents(edf.blink, t0, t1, g.primaryEye);
end

function e = pickEye(edf)
% Whichever eye lost fewer samples over the whole recording.
missL = mean(isnan(edf.samp.xL));
missR = mean(isnan(edf.samp.xR));
if missR < missL, e = 2; else, e = 1; end
end

function m = meanNaN(X)
m = mean(X, 2, 'omitnan');
m(all(isnan(X),2)) = NaN;
end

function E = subEvents(src, t0, t1, eye)
sel = src.tstart >= t0 & src.tstart <= t1;
if nargin >= 4 && ~isempty(eye), sel = sel & src.eye == eye; end
fn = fieldnames(src);
E = struct();
for i = 1:numel(fn), E.(fn{i}) = src.(fn{i})(sel); end
end

function t = firstTime(txt, tm, prefix)
i = find(startsWith(txt, prefix), 1);
if isempty(i), t = NaN; else, t = tm(i); end
end

function v = firstVec(txt, prefix, n)
i = find(startsWith(txt, prefix), 1);
v = nan(1,n);
if isempty(i), return; end
x = sscanf(txt{i}(numel(prefix)+1:end), '%f')';
v(1:min(n,numel(x))) = x(1:min(n,numel(x)));
end

function n = sumLost(txt)
hit = find(startsWith(txt, 'ERROR MESSAGES LOST'));
n = 0;
for i = 1:numel(hit)
    v = sscanf(txt{hit(i)}(20:end), '%f', 1);
    if ~isempty(v), n = n + v; end
end
end

% -----------------------------------------------------------------------
function ml = lossAccounting(edf, segMain)
ml.totalLost = sum(edf.lost.n);
ml.nBursts   = numel(edf.lost.n);
% expected vs observed for the content markers that sit in the pre-flip burst
counts = @(p) sum(startsWith(edf.msg.text, p));
nTrials = numel(segMain);
ml.expectedItemPos = 0;
ml.observedItemPos = counts('ITEM_POS');
ml.observedPlaceholder = counts('PLACEHOLDER_POS');
ml.observedLumEnc  = counts('LUM_ENCODING');
ml.nMainTrials = nTrials;
aff = 0;
for i = 1:nTrials
    if sumLost(edf.msg.text(segMain(i).i0:segMain(i).i1)) > 0, aff = aff + 1; end
end
ml.fracTrialsAffected = aff / max(nTrials,1);
ml.nTrialsAffected = aff;
end

% -----------------------------------------------------------------------
function Q = qualityTable(trials, g)
n = numel(trials);
Q = table();
Q.trial = [trials.trial]';
Q.block = [trials.block]';
Q.cell  = categorical({trials.cell}');
Q.pctValid = nan(n,1); Q.nBlink = nan(n,1); Q.medBlinkDur = nan(n,1);
Q.blinkPct = nan(n,1); Q.nFix = nan(n,1); Q.nSacc = nan(n,1);
Q.baselineOffsetDeg = nan(n,1); Q.pupilMissingPct = nan(n,1);
Q.nMsgLost = [trials.nMsgLost]';
for i = 1:n
    tr = trials(i);
    Q.pctValid(i) = 100 * mean(tr.valid);
    Q.pupilMissingPct(i) = 100 * mean(isnan(tr.p));
    Q.nBlink(i) = numel(tr.blink.tstart);
    if Q.nBlink(i) > 0, Q.medBlinkDur(i) = median(tr.blink.dur); end
    trialDur = tr.ev.trialEnd - tr.ev.trialStart;
    Q.blinkPct(i) = 100 * sum(tr.blink.dur) / max(1, trialDur);
    Q.nFix(i)  = numel(tr.fix.tstart);
    Q.nSacc(i) = numel(tr.sacc.tstart);
    % Median distance from screen centre during this trial's ITI baseline -
    % the drift proxy, since the experiment runs no drift correction.
    if ~isnan(tr.ev.baseline)
        w = tr.t >= tr.ev.baseline & tr.t <= tr.ev.trialEnd;
        if any(w & tr.valid)
            d = hypot(tr.x(w & tr.valid) - g.center(1), tr.y(w & tr.valid) - g.center(2));
            Q.baselineOffsetDeg(i) = median(d) / g.pxPerDeg;
        end
    end
end
end
