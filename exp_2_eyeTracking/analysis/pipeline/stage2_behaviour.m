function B = stage2_behaviour(subj)
% STAGE 2  Behavioural integrity check + tidy trial tables.
%
% Builds:
%   B.main     one row per completed main-phase trial
%   B.learn    one row per completed learning-phase trial
%   B.practice one row per practice trial
%   B.qc       struct of integrity checks, each with a pass/fail flag
%   B.cfg      per-participant configuration recovered from the handoff
%
% Everything downstream reads these tables, never the raw matrices.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
fprintf('=== STAGE 2: behavioural data, subject %s ===\n', P.subj);

S = P.subj;
qc = struct();

% ---------------------------------------------------------------- config
h = load(fullfile(P.dataDir, 'ChunkColorSetSampleTemp.mat'));
cfg.ChunkConfig     = h.ChunkConfig;
cfg.ColorAssignment = h.ColorAssignment;
cfg.ChunkCornerSet  = h.ChunkConfig.ChunkCornerSet;
cfg.GapsCornerSet   = h.ChunkConfig.GapsCornerSet;
cfg.rotationOffset  = h.ChunkConfig.rotationOffset;
cfg.paletteName     = h.ColorAssignment.paletteName;
cfg.chunkIdx        = h.ColorAssignment.chunkIdx;
cfg.nonChunkIdx     = h.ColorAssignment.nonChunkIdx;

sp = load(fullfile(P.dataDir, ['sbj_' S '_r0013MainSIandP.mat']));
cfg.p    = sp.SIandP_main.p;
cfg.info = sp.SIandP_main.SubjectInfo;

lp = load(fullfile(P.dataDir, ['sbj_' S '_r0013SIandP.mat']));
cfg.infoLearn = lp.SIandP.SubjectInfo;

fprintf('  palette=%s  rotationOffset=%d  chunk1 vertices=[%s]  chunk2=[%s]\n', ...
    cfg.paletteName, cfg.rotationOffset, ...
    num2str(cfg.ChunkCornerSet(1,:)), num2str(cfg.ChunkCornerSet(2,:)));
fprintf('  background grey=%.4f  pxPerDeg=%.2f (screenCal, %.0f cm)\n', ...
    cfg.p.grey, cfg.p.screenCal.pxPerDeg, cfg.p.screenCal.distanceCm);

% -- the handoff must agree with itself
qc.handoffConsistent = pass(isequal(sort(cfg.ChunkCornerSet(:)'), 1:6) && ...
    isempty(intersect(cfg.ChunkCornerSet(1,:), cfg.ChunkCornerSet(2,:))), ...
    'chunk vertex sets are a clean non-overlapping partition of the hexagon');
qc.paletteInherited = pass(strcmp(cfg.paletteName, cfg.p.colorPalette), ...
    sprintf('main phase ran the learned palette (%s)', cfg.paletteName));
qc.subjectInfoMatch = pass(strcmp(cfg.info.Age, cfg.infoLearn.Age) && ...
    strcmp(cfg.info.Gender, cfg.infoLearn.Gender), ...
    sprintf('subject info identical across phases (learn: age %s, main: age %s)', ...
    cfg.infoLearn.Age, cfg.info.Age));

% ------------------------------------------------------------ main phase
d = load(fullfile(P.dataDir, ['sbj_' S '_total.mat']));      DM = d.DesignMatrix_main;
t = load(fullfile(P.dataDir, ['sbj_' S '_timing_total.mat'])); TM = t.data_timing;
c = load(fullfile(P.dataDir, ['sbj_' S 'ColorMeta.mat']));   DC = c.data_Colors;

% A trial counts as completed when its RT was written back.
done = DM(:,15) > 0;
nDone = sum(done);
lastDone = find(done, 1, 'last');
qc.mainContiguous = pass(all(done(1:lastDone)), ...
    sprintf('%d completed main trials with no gaps (last = %d)', nDone, lastDone));

idx = find(done);
M = table();
M.trial        = DM(idx,2)*0 + idx;              % global trial number
M.block        = DM(idx,1);
M.trialInBlock = DM(idx,2);
M.encodingType = DM(idx,3);
M.chunkID      = DM(idx,4);
M.nonChunkSet  = DM(idx,5);
M.cueCount     = DM(idx,6);
M.firstCueTarget  = DM(idx,7);
M.firstCueIndex   = DM(idx,8);
M.secondCueTarget = DM(idx,9);
M.secondCueIndex  = DM(idx,10);
M.transitionType  = DM(idx,11);
M.response        = DM(idx,13);
M.correct         = DM(idx,14);
M.rt              = DM(idx,15);
M.targetColorIdx  = DM(idx,17);
M.respColorIdx    = DM(idx,18);
M.firstCueVertex  = DM(idx,19);
M.secondCueVertex = DM(idx,20);
M.targetHueDeg    = DM(idx,22);
M.respHueDeg      = DM(idx,23);
M.hueErrorDeg     = DM(idx,24);

% Timing (seconds, GetSecs clock) - only used for internal consistency here;
% the EDF clock is what the gaze analysis uses.
M.trialOnset    = TM(idx,1);
M.encodingOnset = TM(idx,3);
M.isi1Onset     = TM(idx,4);
M.cue1Onset     = TM(idx,5);
M.isi2Onset     = TM(idx,6);
M.cue2Onset     = TM(idx,7);
M.respOnset     = TM(idx,9);
M.respEnd       = TM(idx,10);
M.feedbackOnset = TM(idx,11);
M.itiOnset      = TM(idx,12);

% Per-trial item detail - the AOI join key.
nT = numel(idx);
M.itemVertices  = nan(nT,6);
M.itemPoolIdx   = nan(nT,6);
M.itemIsChunk   = nan(nT,6);
M.nItems        = nan(nT,1);
M.lumEncoding   = nan(nT,1);
M.lumRetention  = nan(nT,1);
M.lumDelta      = nan(nT,1);
for i = 1:nT
    tr = idx(i); bk = DM(tr,1);
    s = DC{bk, tr};
    if isempty(s), continue; end
    % encoding_main.m codes ItemIsChunk as 1 = chunk, 2 = non-chunk despite the
    % name. Normalise to a real 1/0 flag here so nothing downstream has to
    % remember that, and a `== 0` test means what it looks like.
    v = s.ItemVertices(:)'; p = s.ItemPoolIdx(:)';
    k = double(s.ItemIsChunk(:)' == 1);
    M.nItems(i) = numel(v);
    M.itemVertices(i,1:numel(v)) = v;
    M.itemPoolIdx(i,1:numel(p))  = p;
    M.itemIsChunk(i,1:numel(k))  = k;
    if isfield(s,'encodingLuminance'),  M.lumEncoding(i)  = s.encodingLuminance;  end
    if isfield(s,'retentionLuminance'), M.lumRetention(i) = s.retentionLuminance; end
    if isfield(s,'luminanceDelta'),     M.lumDelta(i)     = s.luminanceDelta;     end
end

% ---------------------------------------------------------- RESCORING
% The experiment scores continuous-wheel responses against
% paletteHues(TargetPoolIdx). That lookup is wrong: ColorPool is built with an
% interleaved read (experimentalSettings.m:196,
% ChunkColorSet{mod(i,4)+1}(floor(i/4)+1,:)) while paletteHues is stored in
% linear hue order, so pool index i is NOT the colour at paletteHues(i).
% The true hue is measured here from the RGB that was actually drawn, which
% cannot be wrong whatever the indexing does.
cfg.poolHueTrue = arrayfun(@(i) srgbToLabHue(cfg.ColorAssignment.ColorPool(i,:)), (1:12)');
cfg.poolHueLabelled = cfg.ColorAssignment.paletteHues(:);
cfg.hueLabelOffset = wrapTo180(cfg.poolHueTrue - cfg.poolHueLabelled);
cfg.hueLabelBroken = max(abs(cfg.hueLabelOffset)) > 5;

M.targetHueTrueDeg = cfg.poolHueTrue(M.targetColorIdx);
M.hueErrorTrueDeg  = wrapTo180(M.respHueDeg - M.targetHueTrueDeg);
M.correctTrue      = double(abs(M.hueErrorTrueDeg) <= cfg.p.continuousToleranceDeg);
M.correctAsRun     = M.correct;
M.hueErrorAsRunDeg = M.hueErrorDeg;
% From here on `correct` and `hueErrorDeg` mean the corrected values; the
% as-run columns are kept beside them so nothing is hidden.
M.correct     = M.correctTrue;
M.hueErrorDeg = M.hueErrorTrueDeg;

qc.hueLabelling = pass(~cfg.hueLabelBroken, sprintf( ...
    ['ColorPool row i is the colour at paletteHues(i)   ' ...
     '[max mismatch %.0f deg; as-run hit rate %.3f, corrected %.3f]'], ...
    max(abs(cfg.hueLabelOffset)), mean(M.correctAsRun), mean(M.correctTrue)));

% Derived: the probed colour is always the LAST cued position.
M.probedVertex = M.secondCueVertex;
M.probedVertex(M.cueCount == 1) = M.firstCueVertex(M.cueCount == 1);
M.probedIsChunk = nan(nT,1);
for i = 1:nT
    j = find(M.itemVertices(i,:) == M.probedVertex(i), 1);
    if ~isempty(j), M.probedIsChunk(i) = M.itemIsChunk(i,j); end
end
M.cell = designCell(M);
M.absErrDeg = abs(M.hueErrorDeg);

% -- integrity of the main table
qc.itemDetailPresent = pass(all(~isnan(M.nItems)), ...
    sprintf('per-trial item detail present for all %d trials', nT));
qc.nItemsMatchType = pass(all(M.nItems(M.encodingType==1) == 6) && ...
    all(M.nItems(M.encodingType~=1) == 3), ...
    'set size matches EncodingType on every trial (6 / 3 / 3)');
qc.probeIsLastCue = pass(all(M.probedVertex(M.cueCount==2) == M.secondCueVertex(M.cueCount==2)), ...
    'probed vertex equals the last cued vertex');
qc.cuedVertexIsShown = pass(all(arrayfun(@(i) ...
    any(M.itemVertices(i,:) == M.firstCueVertex(i)), (1:nT)')), ...
    'every cued vertex held an item on that trial');
% Trials with no response are excluded, not counted as inconsistent. Since the
% 6 s response deadline (v6x) a timeout legitimately leaves respHueDeg and
% HueErrorDeg as NaN, and `abs(NaN) < 1e-3` is FALSE, so `all(...)` failed the
% whole check on sbj_61 because of 2 timeouts out of 252. The NaNs are the
% intended encoding of "unanswered"; what this check tests is whether the
% ANSWERED trials were scored correctly.
answered = ~isnan(M.respHueDeg) & ~isnan(M.hueErrorAsRunDeg);
nSkip = sum(~answered);
skipNote = '';
if nSkip > 0
    skipNote = sprintf(' [%d unanswered trial(s) excluded]', nSkip);
end
qc.hueErrorConsistent = pass( ...
    all(abs(wrapTo180(M.respHueDeg(answered) - M.targetHueDeg(answered)) ...
            - M.hueErrorAsRunDeg(answered)) < 1e-3), ...
    ['as-run HueErrorDeg equals the wrapped response-minus-labelled-target difference' skipNote]);
tol = cfg.p.continuousToleranceDeg;
qc.correctMatchesTolerance = pass(all(M.correctAsRun == (abs(M.hueErrorAsRunDeg) <= tol)), ...
    sprintf('as-run ResponseCheck == (|hue error| <= %g deg) on every trial', tol));

% Swap errors, scored against the TRUE hues of the items actually shown.
M.matchedItem = nan(nT,1);          % which shown item the response landed on
for i = 1:nT
    v = M.itemVertices(i,:); p = M.itemPoolIdx(i,:);
    k = ~isnan(v);
    if ~any(k), continue; end
    d = abs(wrapTo180(M.respHueDeg(i) - cfg.poolHueTrue(p(k))'));
    [dm, j] = min(d);
    if dm <= tol
        vk = v(k);
        M.matchedItem(i) = double(vk(j) == M.probedVertex(i));   % 1 target, 0 swap
    end
end
qc.swapRate = pass(true, sprintf( ...
    'responses within %g deg: %d on the probed item, %d on a different shown item, %d on neither', ...
    tol, sum(M.matchedItem==1), sum(M.matchedItem==0), sum(isnan(M.matchedItem))));

B.main = M;

% ------------------------------------------------------- learning phase
lw = load(fullfile(P.dataDir, ['sbj_' S '_r0013LP_workspace.mat']), 'data_LP2');
LP = lw.data_LP2;                       % trial ChunkRand CueIndex cued resp check rt
lDone = LP(:,1) > 0 & LP(:,7) > 0;
L = table();
L.trial      = LP(lDone,1);
L.chunkID    = LP(lDone,2);
L.cueIndex   = LP(lDone,3);
L.cuedColor  = LP(lDone,4);
L.respColor  = LP(lDone,5);
L.correct    = LP(lDone,6);
L.rt         = LP(lDone,7);
% Study trials are the ones that showed the encoding display, i.e. trial <=
% beginFromCue. Read it from the session's own p, never hardcode it: it was 12
% before 2026-08-21 and is 24 in v6x, so a fixed 12 mislabels trials 13-24 of
% every v6x session as cue-only when the display was in fact on screen.
nStudy = 12;                                   % pre-v6x default
if isfield(cfg.p, 'nStudyTrials'), nStudy = cfg.p.nStudyTrials; end
L.encodingShown = L.trial <= nStudy;
B.learn = L;

% Two different things, reported separately rather than conflated. Running to
% the ceiling is a legitimate outcome - it means criterion was not reached - so
% it must not read as a broken file. What would be broken is trailing rows that
% survived the trim, or more rows than were ever planned.
reachedCriterion = height(L) < size(LP,1);
qc.learnRowsUsed = pass(height(L) <= size(LP,1) && height(L) > 0, sprintf(...
    'learning phase used %d of %d planned trials (%s)', ...
    height(L), size(LP,1), ...
    ternaryStr(reachedCriterion, 'stopped early at criterion', 'ran to the ceiling')));

% ------------------------------------------------------------- practice
pr = load(fullfile(P.dataDir, ['sbj_' S '_practice.mat']));
PM = pr.DesignMatrix_practice;
pDone = PM(:,15) > 0;
Pr = table();
Pr.trial      = find(pDone);
Pr.correctAsRun = PM(pDone,14);
Pr.rt         = PM(pDone,15);
Pr.hueErrorAsRunDeg = PM(pDone,24);
Pr.respHueDeg = PM(pDone,23);
Pr.targetColorIdx = PM(pDone,17);
% Same rescoring as the main phase - the practice block ran the same wheel.
Pr.hueErrorDeg = wrapTo180(Pr.respHueDeg - cfg.poolHueTrue(Pr.targetColorIdx));
Pr.correct = double(abs(Pr.hueErrorDeg) <= tol);
B.practice = Pr;

% Practice has been two FIXED parts since 2026-08-20 - a guided curriculum, each
% stage introduced by its own text screen, then a shuffled mixed block - with no
% accuracy-based early exit. Sessions recorded before that ran a single
% variable-length block with a rolling-accuracy criterion, so the check has to
% recognise both rather than call the old data broken.
if isfield(cfg.p, 'practiceIntro') && isfield(cfg.p, 'practiceMixedTrials')
    nGuided = sum(arrayfun(@(x) size(x.cells,1), cfg.p.practiceIntro));
    expected = nGuided + cfg.p.practiceMixedTrials;
    qc.practiceLength = pass(height(Pr) == expected, sprintf( ...
        'practice ran %d trials, the fixed %d (%d guided + %d mixed)', ...
        height(Pr), expected, nGuided, cfg.p.practiceMixedTrials));
else
    qc.practiceLength = pass(true, sprintf( ...
        'practice ran %d trials under the pre-2026-08-20 variable-length design', ...
        height(Pr)));
end

% --------------------------------------------------------- CSV integrity
csvMain = fullfile(P.dataDir, ['sbj_' S '_total.csv']);
nCsv = countRows(csvMain);
qc.csvNotTrimmed = pass(nCsv == nDone, sprintf(...
    'exported CSV has %d rows for %d completed trials', nCsv, nDone));

B.qc  = qc;
B.cfg = cfg;
B.n   = struct('main', nDone, 'learn', height(L), 'practice', height(Pr));

printQC(qc);
save(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', S)), 'B');
fprintf('  saved %s\n', fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', S)));
end

% =======================================================================
function c = designCell(M)
% Map each trial to its A1..C2 label.
spec = { 1,1,1,1,'A1'; 1,1,2,2,'A2'; 1,2,1,1,'A3'; 1,2,2,2,'A4'; ...
         1,2,1,2,'A5'; 1,2,2,1,'A6'; 2,1,1,1,'B1'; 2,2,1,1,'B2'; ...
         3,1,2,2,'C1'; 3,2,2,2,'C2' };
c = repmat({'??'}, height(M), 1);
for r = 1:size(spec,1)
    hit = M.encodingType == spec{r,1} & M.cueCount == spec{r,2} & ...
          M.firstCueTarget == spec{r,3} & M.secondCueTarget == spec{r,4};
    c(hit) = spec(r,5);
end
c = categorical(c);
end

function s = pass(tf, msg)
s = struct('ok', logical(tf), 'msg', msg);
end

function printQC(qc)
fn = fieldnames(qc);
fprintf('\n  --- integrity checks ---\n');
for i = 1:numel(fn)
    mark = 'FAIL'; if qc.(fn{i}).ok, mark = ' ok '; end
    fprintf('  [%s] %-24s %s\n', mark, fn{i}, qc.(fn{i}).msg);
end
fprintf('\n');
end

function n = countRows(f)
n = NaN;
if exist(f,'file') ~= 2, return; end
fid = fopen(f); fgetl(fid); n = 0;
while ischar(fgetl(fid)), n = n + 1; end
fclose(fid);
end

function y = wrapTo180(x)
y = mod(x + 180, 360) - 180;
y(y == -180 & x > 0) = 180;
end

function h = srgbToLabHue(rgb)
% sRGB (0-1) -> CIE L*a*b* hue angle in degrees. Measured from the RGB that
% was actually drawn, so it is independent of any index bookkeeping.
rgb = rgb(:)';
lin = (rgb <= 0.04045) .* (rgb/12.92) + (rgb > 0.04045) .* (((rgb+0.055)/1.055).^2.4);
Mx = [0.4124564 0.3575761 0.1804375; ...
      0.2126729 0.7151522 0.0721750; ...
      0.0193339 0.1191920 0.9503041];
xyz = (Mx * lin')';
white = [0.95047, 1.00000, 1.08883];
t = xyz ./ white;
f = (t > 0.008856) .* (t.^(1/3)) + (t <= 0.008856) .* (7.787*t + 16/116);
h = mod(atan2d(200*(f(2)-f(3)), 500*(f(1)-f(2))), 360);
end

function s = ternaryStr(c, a, b)
if c, s = a; else, s = b; end
end
