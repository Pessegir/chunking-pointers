function verify_fixes()
% Checks the post-pilot fixes without needing a display or a tracker.
%
% The scoring fix is the one that matters, and it is testable offline: rebuild the
% pool exactly the way experimentalSettings.m does, derive the hues the way it now
% does, and confirm each pool colour really is the colour at its own hue.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root, 'code', 'shared'));
fprintf('experiment root: %s\n\n', root);
fails = 0;

%% ---- 1. the hue lookup is now correct -------------------------------------
pd = load(fullfile(root, 'stimuli', 'ChunkColorSet_isoluminant.mat'));
ChunkColorSet = pd.ChunkColorSet;
nPool = numel(ChunkColorSet);

ColorCells = cell(nPool*3, 1);
for i = 0:nPool*3-1
    ColorCells{i+1} = ChunkColorSet{mod(i,nPool)+1}(floor(i/nPool)+1, :);
end
ColorMatrix = cell2mat(ColorCells);

hueOld = pd.paletteHues(:);              % what the code used to score against
hueNew = srgbToLabHue(ColorMatrix);      % what it scores against now

fprintf('idx   old label   new (measured)   old error\n');
for i = 1:12
    fprintf('%3d %10.1f %14.1f %+11.1f\n', i, hueOld(i), hueNew(i), ...
        mod(hueOld(i) - hueNew(i) + 180, 360) - 180);
end
worstOld = max(abs(mod(hueOld - hueNew + 180, 360) - 180));
fprintf('\nworst error under the old lookup: %.1f deg\n', worstOld);
fails = fails + check(worstOld > 5, ...
    'the old lookup really was wrong (so this test is testing something)');

% Round trip: rebuild each colour from (L*, C*, measured hue) and compare.
maxDev = 0;
for i = 1:12
    rgb = labHueToSrgb(pd.paletteLstar, pd.paletteCstar, hueNew(i));
    maxDev = max(maxDev, norm(rgb - ColorMatrix(i,:)));
end
fprintf('worst round-trip deviation, measured hue -> sRGB: %.5f\n', maxDev);
fails = fails + check(maxDev < 0.02, 'every pool colour is reconstructible from its measured hue');

% Hues must still be the 12 distinct multiples of 30, just reordered.
fails = fails + check(numel(unique(round(hueNew))) == 12, '12 distinct hues');
fails = fails + check(max(abs(sort(round(hueNew)) - (0:30:330)')) == 0, ...
    'the measured hues are exactly the 12 palette hues, reordered');

%% ---- 2. srgbToLabHue is a true inverse ------------------------------------
h = (0:5:355)';
rt = srgbToLabHue(labHueToSrgb(65, 36, h));
err = max(abs(mod(rt - h + 180, 360) - 180));
fprintf('\nsrgbToLabHue(labHueToSrgb(h)) worst error over 72 hues: %.4f deg\n', err);
fails = fails + check(err < 0.5, 'srgbToLabHue inverts labHueToSrgb');

%% ---- 3. every changed file parses ----------------------------------------
fprintf('\nsyntax check:\n');
files = [dir(fullfile(root, '*.m')); ...
         dir(fullfile(root, 'code', '*', '*.m')); ...
         dir(fullfile(root, 'tools', '*.m'))];
nProb = 0;
for i = 1:numel(files)
    f = fullfile(files(i).folder, files(i).name);
    msgs = checkcode(f, '-id', '-struct');
    % Only hard parse failures matter here; style warnings are not the point.
    hardIds = {'SYNER','BADCH','NOPTS','ENDCT','STRIN','PFUNC','MDOTM','MSNU', ...
               'UNTRM','MCHNC','ILCMT'};
    keep = false(numel(msgs), 1);
    for j = 1:numel(msgs)
        if isfield(msgs(j), 'id') && any(strcmp(msgs(j).id, hardIds))
            keep(j) = true;
        end
    end
    hard = msgs(keep);
    if ~isempty(hard)
        nProb = nProb + 1;
        fprintf('  PROBLEM %s\n', files(i).name);
        for k = 1:numel(hard)
            fprintf('    line %d: %s\n', hard(k).line, hard(k).message);
        end
    end
end
fails = fails + check(nProb == 0, sprintf('%d files parse with no syntax errors', numel(files)));

% checkcode cannot see an argument-count mismatch, and one slipped through when
% DesignMatrixMainr0013 gained an argument: runPracticePhase kept calling the old
% 3-argument form and would have thrown mid-session. Check every call site.
calls = 0; badCalls = {};
for i = 1:numel(files)
    txt = fileread(fullfile(files(i).folder, files(i).name));
    if strcmp(files(i).name, 'DesignMatrixMainr0013.m'), continue; end
    for m = regexp(txt, 'DesignMatrixMainr0013\(([^)]*)\)', 'tokens')
        calls = calls + 1;
        if numel(strsplit(m{1}{1}, ',')) ~= 4
            badCalls{end+1} = sprintf('%s: %s', files(i).name, m{1}{1}); %#ok<AGROW>
        end
    end
end
detail = '';
if ~isempty(badCalls), detail = [' -- WRONG: ' strjoin(badCalls, '; ')]; end
fails = fails + check(isempty(badCalls), sprintf( ...
    '%d DesignMatrixMainr0013 call sites all pass 4 arguments%s', calls, detail));

%% ---- 4b. no marker burst between a timing wait and its flip -------------
%
% The idiom throughout the trial sequence is
%     WaitSecs('UntilTime', anchor + duration - 0.5*ifi);  Screen('Flip', ...)
% where -0.5*ifi wakes half a frame early so the Flip catches the vsync at the
% target time. Anything executed between the wait and the flip eats that margin,
% and eyeTrackMessage deliberately BLOCKS for msgGapMs before each message.
%
% This is not hypothetical. The encoding flip once had 17 markers in that gap -
% ~34 ms against an 8.3 ms margin at 60 Hz - and landed two frames late on every
% trial: sbj_51 measured TRIALFIX -> ENCODING at 533 ms against a nominal 500.
% Nothing errored and no analysis window moved, because the windows anchor to the
% markers themselves; only p.durations quietly stopped describing the display.
fprintf('\nflip timing:\n');
seqFiles = {fullfile(root,'code','mainPhase','encoding_main.m'), ...
            fullfile(root,'code','mainPhase','response_and_feedbackScreen_main.m'), ...
            fullfile(root,'code','learningPhase','encoding.m')};
budgetMs = 8.3;      % 0.5*ifi at 60 Hz
gapMs    = 2;        % eyeTrack.msgGapMs default
offenders = {};
for i = 1:numel(seqFiles)
    if ~isfile(seqFiles{i}), continue; end
    L = strsplit(fileread(seqFiles{i}), newline);
    waitAt = 0;
    for n = 1:numel(L)
        ln = strtrim(L{n});
        if startsWith(ln, '%'), continue; end
        if contains(ln, "WaitSecs('UntilTime'")
            waitAt = n; nMsg = 0;
        elseif waitAt > 0 && contains(ln, 'eyeTrackMessage(')
            nMsg = nMsg + 1;
        elseif waitAt > 0 && contains(ln, "Screen('Flip'")
            if nMsg * gapMs > budgetMs
                [~, nm, ext] = fileparts(seqFiles{i});
                offenders{end+1} = sprintf('%s%s L%d->L%d: %d markers (~%.0f ms > %.1f ms)', ...
                    nm, ext, waitAt, n, nMsg, nMsg*gapMs, budgetMs); %#ok<AGROW>
            end
            waitAt = 0;
        end
    end
end
detail = '';
if ~isempty(offenders), detail = [' -- ' strjoin(offenders, '; ')]; end
fails = fails + check(isempty(offenders), sprintf( ...
    'no marker burst sits between a timing wait and its flip%s', detail));

%% ---- 5. the fixation point is untouched ----------------------------------
fprintf('\nfixation point:\n');
es = fileread(fullfile(root, 'code', 'mainPhase', 'experimentalSettings_main.m'));
fails = fails + check(contains(es, "fixationMode"), 'fixationMode still present');

% Look inside the instruction string only. Searching the whole file would match
% the comment above it, which quotes the old wording on purpose.
instr = regexp(es, 'P2Instruction_text_part1 = sprintf\(.*?\);', 'match', 'once');
fails = fails + check(~isempty(instr), 'found the instruction assignment');
fails = fails + check(~contains(instr, 'Focus on the fixation point'), ...
    'the instruction no longer tells participants to fixate');
fails = fails + check(contains(instr, 'move your eyes freely'), ...
    'the instruction now says gaze is free');
fails = fails + check(contains(instr, 'memorize the colors visually'), ...
    'the memorise-visually instruction is kept');

lc = regexp(es, 'LumControl_text.*?''\];', 'match', 'once');
fails = fails + check(contains(lc, 'keep your eyes on the dot'), ...
    'the luminance-control block still asks for fixation (deliberate)');

%% ---- 6. the no-op contract still holds ----------------------------------
% Every eyeTrack* helper must return silently with no hardware, so the whole
% experiment runs with useEyeTracker = false. New helpers must not break that.
fprintf('\nno-op contract (useEyeTracker = false):\n');
off = struct('enabled', false, 'initialized', false);
ok = true;
try
    eyeTrackMessage(off, 'TEST %d', 1);
    eyeTrackDriftCorrect(off, 960, 540);
    eyeTrackCalibrate(off);
    o2 = eyeTrackSetup(off, [], 1920, 1080, '99', 'test');   % no bgLevel on purpose
    ok = ok && ~o2.initialized;
catch ME
    ok = false;
    fprintf('    threw: %s\n', ME.message);
end
fails = fails + check(ok, 'helpers are silent no-ops with the tracker disabled');

%% ---- 7. the message throttle paces --------------------------------------
% The pacing sits AFTER the enabled/initialized check - there is no point pacing
% messages that are never sent - so timing it needs initialized = true, which
% means Eyelink() gets called. Shadow it with a stub for the duration.
fprintf('\nmessage throttle:\n');
stubDir = fullfile(tempname);
mkdir(stubDir);
cleanup = onCleanup(@() cleanupStub(stubDir));
fid = fopen(fullfile(stubDir, 'Eyelink.m'), 'w');
fprintf(fid, 'function varargout = Eyelink(varargin)\n%% test stub\nvarargout{1} = 0;\nend\n');
fclose(fid);
addpath(stubDir, '-begin');
rehash path

on = struct('enabled', true, 'initialized', true, 'msgGapMs', 2);
eyeTrackMessage(on, 'PRIME');            % seed the persistent timer
t0 = GetSecs;
for i = 1:13, eyeTrackMessage(on, 'BURST %d', i); end
paced = (GetSecs - t0) * 1000;

off2 = on; off2.msgGapMs = 0;
eyeTrackMessage(off2, 'PRIME');
t0 = GetSecs;
for i = 1:13, eyeTrackMessage(off2, 'BURST %d', i); end
unpaced = (GetSecs - t0) * 1000;

rmpath(stubDir); rehash path
fprintf('  13 messages: %.1f ms with msgGapMs = 2, %.2f ms with 0\n', paced, unpaced);
fprintf('  (the pilot sent its burst of 13 unpaced and lost most of it)\n');
fails = fails + check(paced > 20, 'the throttle actually paces a burst');
fails = fails + check(paced < 200, ...
    'a paced burst still fits well inside the 500 ms pre-encoding fixation');
fails = fails + check(unpaced < paced/2, 'msgGapMs = 0 disables the throttle');

%% ---- 8. the reduced design generates correctly ---------------------------
fprintf('\ndesign matrix (Blocks=6, repsOneCue=3, repsTwoCue=5):\n');
addpath(fullfile(root, 'code', 'mainPhase'));
[D, TrialNum] = DesignMatrixMainr0013(6, 3, 5, 88);
et = D(:,3); cc = D(:,6); f = D(:,7); sc = D(:,9); blk = D(:,1);

fails = fails + check(TrialNum == 42, sprintf('block size derives to 42 (got %d)', TrialNum));
fails = fails + check(size(D,1) == 252, sprintf('252 trials (got %d)', size(D,1)));
fails = fails + check(sum(cc==1) == 72 && sum(cc==2) == 180, ...
    sprintf('72 one-cue / 180 two-cue  (%.1f%% one-cue)', 100*mean(cc==1)));
fails = fails + check(all(accumarray(blk,1) == 42), 'every block holds exactly 42 trials');
oneCuePerBlock = accumarray(blk, cc==1);
fails = fails + check(all(oneCuePerBlock == 12), 'every block holds exactly 12 one-cue trials');

pairs = zeros(2,2);
for a=1:2, for b=1:2, pairs(a,b) = sum(et==1 & cc==2 & f==a & sc==b); end, end
fails = fails + check(all(pairs(:) == 30), ...
    sprintf('all four 6-colour cue pairs equal at 30 (got %s)', mat2str(pairs(:)')));
% 6-colour has 2 one-cue + 4 two-cue cells = 6*(2*3 + 4*5) = 156.
% chunk-only and indep-only have 1 of each = 6*(3 + 5) = 48 apiece.
fails = fails + check(sum(et==1)==156 && sum(et==2)==48 && sum(et==3)==48, ...
    sprintf('display types %d / %d / %d, expected 156 / 48 / 48', ...
            sum(et==1), sum(et==2), sum(et==3)));

fprintf('  pooled eye Ns:  ISI1 6-col %d | ISI2 first->chunk %d vs ->indep %d\n', ...
    sum(et==1), sum(et==1 & f==1), sum(et==1 & f==2));
fails = fails + check(sum(et==1 & f==1) == sum(et==1 & f==2), ...
    'ISI2 pooled contrast is balanced');

% chunk / vertex-set balance must survive unequal cells
bal = true;
for e = 1:3
    for a = 1:2
        k = et==e & f==a;
        if sum(k) > 0
            v = D(k, 4); if e==3, v = D(k, 5); end
            if abs(mean(v==1) - 0.5) > 0.2, bal = false; end
        end
    end
end
fails = fails + check(bal, 'ChunkID / NonChunkSet stay balanced within each cell');

%% ---- 8b. the two-part practice builds ------------------------------------
fprintf('\npractice phase:\n');
intro = struct('text', {}, 'cells', {});
intro(1).text = 'three new';   intro(1).cells = [3 1 0; 3 1 0];
intro(2).text = 'three chunk'; intro(2).cells = [2 1 1; 2 1 2];
intro(3).text = 'six';         intro(3).cells = [1 1 1; 1 1 2; 1 1 1; 1 1 2; 1 1 1; 1 1 2];
intro(4).text = 'second cue';  intro(4).cells = [3 2 0; 2 2 1; 1 2 1; 1 2 2; 1 2 1; ...
                                                 3 2 0; 2 2 2; 1 2 2; 1 2 1; 1 2 2];
nMixed = 24;

pool = DesignMatrixMainr0013(6, 3, 5, 88);
used = false(size(pool,1),1);
nGuided = sum(arrayfun(@(x) size(x.cells,1), intro));
PM = zeros(nGuided + nMixed, size(pool,2));
introAt = repmat({''}, nGuided + nMixed, 1);
okBuild = true; k = 0;
for st = 1:numel(intro)
    for j = 1:size(intro(st).cells,1)
        k = k + 1;
        c = intro(st).cells(j,:);
        want = pool(:,3)==c(1) & pool(:,6)==c(2) & ~used;
        if c(3) > 0, want = want & pool(:,4)==c(3); end
        cand = find(want);
        if isempty(cand), okBuild = false; break; end
        pick = cand(randi(numel(cand))); used(pick) = true; PM(k,:) = pool(pick,:);
        if j == 1, introAt{k} = intro(st).text; end
    end
end
fails = fails + check(okBuild, 'every guided step finds an unused design row');

nMixOne = 9;   % practiceMixedOneCue
spareOne = find(~used & pool(:,6)==1);
spareTwo = find(~used & pool(:,6)==2);
fails = fails + check(numel(spareOne) >= nMixOne && numel(spareTwo) >= nMixed-nMixOne, ...
    sprintf('%d one-cue and %d two-cue rows spare for the mixed block', ...
            numel(spareOne), numel(spareTwo)));
sel = [spareOne(randperm(numel(spareOne), nMixOne)); ...
       spareTwo(randperm(numel(spareTwo), nMixed-nMixOne))];
PM(nGuided+1:end,:) = pool(sel(randperm(numel(sel))), :);
fails = fails + check(sum(PM(nGuided+1:end,6)==1) == nMixOne, sprintf( ...
    ['mixed block one-cue count is fixed at %d of %d (%.0f%%) - deliberately ' ...
     'above the real %.0f%% so one-cue trials do not look rare'], ...
    sum(PM(nGuided+1:end,6)==1), nMixed, ...
    100*sum(PM(nGuided+1:end,6)==1)/nMixed, 100*12/42));

wanted = vertcat(intro.cells);
fails = fails + check(isequal(PM(1:nGuided,[3 6]), wanted(:,[1 2])), ...
    'the guided sequence matches the requested order exactly');
pinned = wanted(:,3) > 0;
fails = fails + check(isequal(PM(pinned,4), wanted(pinned,3)), ...
    sprintf('all %d chunk-pinned trials show the requested set', sum(pinned)));

% stage 3 must show each learned set three times
st3 = 5:10;
fails = fails + check(sum(PM(st3,4)==1)==3 && sum(PM(st3,4)==2)==3, ...
    sprintf('stage 3 shows chunk 1 on %d trials and chunk 2 on %d', ...
            sum(PM(st3,4)==1), sum(PM(st3,4)==2)));

% every one-cue type must be introduced before any two-cue trial appears
firstTwoCue = find(PM(1:nGuided,6) == 2, 1);
oneCueTypes = unique(PM(1:firstTwoCue-1, 3));
fails = fails + check(numel(oneCueTypes) == 3, ...
    'all three display types are seen with ONE cue before two cues appear');

lbl = {'6 mixed','3 chunk','3 new'};
fprintf('  part 1 (guided, %d trials):\n', nGuided);
for k = 1:nGuided
    tag = ''; if ~isempty(introAt{k}), tag = sprintf('   <- screen: "%s"', introAt{k}); end
    ch = ''; if PM(k,4) > 0, ch = sprintf(' set %d', PM(k,4)); end
    fprintf('   %2d  %-9s%-6s %d cue%s%s\n', k, lbl{PM(k,3)}, ch, PM(k,6), ...
        char(115*(PM(k,6)>1)), tag);
end
fprintf('  part 2 (mixed, %d trials): %d one-cue, %d two-cue across %d display types\n', ...
    nMixed, sum(PM(nGuided+1:end,6)==1), sum(PM(nGuided+1:end,6)==2), ...
    numel(unique(PM(nGuided+1:end,3))));
perT = (6.20 + 2.51 + 0.67);
fprintf('  length: %d trials = %.1f min of trials + %d text screens\n', ...
    nGuided+nMixed, (nGuided+nMixed)*perT/60, numel(intro)+1);

%% ---- 8c. fixation / cue geometry -----------------------------------------
fprintf('\nfixation circle and cue:\n');
mainTxt  = fileread(fullfile(root, 'r0013MainPhase.m'));
learnTxt = fileread(fullfile(root, 'r0013LearningPhase.m'));
gm = regexp(mainTxt,  'fixationDiameterDeg\s*=\s*([\d.]+)', 'tokens', 'once');
gl = regexp(learnTxt, 'fixationDiameterDeg\s*=\s*([\d.]+)', 'tokens', 'once');
fails = fails + check(~isempty(gm) && ~isempty(gl), 'both entry points set fixationDiameterDeg');
fails = fails + check(strcmp(gm{1}, gl{1}), sprintf( ...
    'fixation size matches across phases (main %s deg, learning %s deg)', gm{1}, gl{1}));
for f = {'code/mainPhase/experimentalSettings_main.m', ...
         'code/learningPhase/experimentalSettings.m'}
    t = fileread(fullfile(root, f{1}));
    fails = fails + check(contains(t, 'fixationDiameterDeg * screenCal.pxPerDeg / 2'), ...
        sprintf('%s derives circleRadius from degrees', f{1}));
end
pxDeg = 37.51;      % pilot calibration
newD = str2double(gm{1});
fprintf('  cue disc: %.2f deg (%.0f px) - was 1.07 deg (40 px) hardcoded\n', ...
    newD, newD*pxDeg);
fprintf('  a 60 deg wedge of it, judged from %.1f deg away at the item ring\n', 5.0);
% must not reach the items
fails = fails + check(newD/2 < 5.0 - 2.0/2, ...
    sprintf('cue disc (radius %.2f deg) stays clear of the item ring at 5 deg', newD/2));

%% ---- 8d. practice can be skipped cleanly ---------------------------------
fprintf('\nskipping practice:\n');
mt = fileread(fullfile(root, 'r0013MainPhase.m'));
fails = fails + check(~isempty(regexp(mt, 'runPractice\s*=\s*(true|false)', 'once')), ...
    'runPractice is a switch in the options block');
% the practice save must be guarded, or skipping writes the real design matrix
% into a file whose name says it is practice data
blk = regexp(mt, 'if practiceRan.*?end', 'match', 'once', 'dotall');
fails = fails + check(contains(blk, '_practice'), ...
    'the sbj_<ID>_practice.mat save sits inside if practiceRan');
fails = fails + check(numel(regexp(mt, "save\(fullfile\(sbj_folder_path, \['sbj_' SbjNo_str '_practice'\]", 'match')) == 1, ...
    'only one practice save, and it is the guarded one');

%% ---- 9. durations and calibration schedule -------------------------------
fprintf('\ndurations and schedule:\n');
d = regexp(es, 'retentionDuration\s*=\s*([\d.]+)', 'tokens', 'once');
fails = fails + check(str2double(d{1}) == 0.8, sprintf('ISI 1 (retention) is %s s', d{1}));
d = regexp(es, 'cueIntervalDuration\s*=\s*([\d.]+)', 'tokens', 'once');
fails = fails + check(str2double(d{1}) == 1.4, sprintf('ISI 2 (cue interval) is %s s', d{1}));

ib = fileread(fullfile(root, 'code', 'mainPhase', 'interBlockScreen.m'));
fails = fails + check(contains(ib, 'mod(iBlock - 1, calibrateEveryNBlocks) == 0'), ...
    'calibration is gated on calibrateEveryNBlocks');
calBlocks = find(mod((1:6)-1, 1) == 0);
em = regexp(fileread(fullfile(root,'r0013MainPhase.m')), ...
    'calibrateEveryNBlocks\s*=\s*(\d+)', 'tokens', 'once');
fails = fails + check(str2double(em{1}) == 1, sprintf( ...
    ['calibrateEveryNBlocks is %s - every block. A drift check only corrects a ' ...
     'translation; a head shift in the break needs a full recalibration'], em{1}));
fprintf('  6 blocks: calibrate at %s, drift check at all 6\n', mat2str(calBlocks));

%% ---- 10. projected session length ----------------------------------------
rt = 2.51; gapT = 0.67;
fixed = 0.5 + 2.0 + 0.8 + 0.15 + 1.4 + 0.15 + 0.2 + 1.0;
per = fixed + rt + gapT;
nCal = numel(calBlocks) + 1;        % blocks + control; practice no longer calibrates
nPrac = 20 + 24;                    % guided + mixed, both fixed
mainMin = 252*per/60 + nPrac*per/60 + 60*(fixed+1.0+gapT)/60 + nCal*(100+20)/60 + 4;
fprintf('\nprojected session (pilot per-trial timing):\n');
fprintf('  fixed display time      %.2f s   (was 5.60 original, 6.80 at 1.4/1.4)\n', fixed);
fprintf('  per trial incl. gap     %.2f s\n', per);
fprintf('  learning phase          %.0f min\n', 9.2);
fprintf('  main phase              %.0f min   (%d calibrations, %d practice trials)\n', ...
    mainMin, nCal, nPrac);
fprintf('  WHOLE SESSION           %.0f min   (was 112)\n', mainMin + 9.2);

fprintf('\n%s  %d check(s) failed\n', repmat('=',1,40), fails);

if fails > 0, error('verify_fixes:failed', '%d check(s) failed', fails); end
end

function n = check(tf, msg)
n = double(~tf);
if tf, fprintf('  [ ok ] %s\n', msg); else, fprintf('  [FAIL] %s\n', msg); end
end

function cleanupStub(d)
% Never leave a stub that shadows Eyelink() on the path.
warning('off', 'MATLAB:rmpath:DirNotFound');
rmpath(d);
warning('on', 'MATLAB:rmpath:DirNotFound');
if exist(d, 'dir'), rmdir(d, 's'); end
rehash path
end
