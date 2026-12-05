function dryrun_mainphase(subj, overrides)
%DRYRUN_MAINPHASE  Execute the main phase headlessly against stubbed Psychtoolbox.
%
%   dryrun_mainphase                       uses the sbj_88 handoff
%   dryrun_mainphase('88')
%   dryrun_mainphase('88', struct('responseDeadline', 0))
%
% `overrides` is applied AFTER the real options block is evaluated, so a branch
% the normal settings never reach can still be executed - the response-deadline
% timeout being the case that prompted it, since the stubbed mouse always clicks
% immediately and `timedOut` would otherwise never be true.
%
% WHY THIS EXISTS. checkcode only parses. It cannot see an undefined variable, a
% wrong argument count, or an index that goes out of range - and one of each has
% already slipped through: runPracticePhase kept calling the 3-argument form of
% DesignMatrixMainr0013 after it grew a fourth, and passed a clean syntax check
% while being certain to throw mid-session. This runs the real scripts, with the
% real options block, against a stubbed Screen/Kb/Mouse layer, so that class of
% error surfaces on a laptop instead of in front of a participant.
%
% It is NOT a test of what the participant sees. Nothing is drawn and every wait
% returns immediately; the clock is fake and monotonic. What it proves is that
% the code paths execute, the trial structure comes out as specified, and the
% saved matrices line up.
%
% Requires an existing handoff (ChunkColorSetSampleTemp.mat) to stand in for a
% learning phase. Using the pilot's is deliberate: it carries the OLD, wrong
% paletteHues, so this also exercises the repair path in experimentalSettings_main.

if nargin < 1, subj = '88'; end
if nargin < 2, overrides = struct(); end
P = paths_r0013(subj);
root = P.expRoot;

stubDir = fullfile(tempname);
mkdir(stubDir);
cleanupObj = onCleanup(@() teardown(stubDir));
writeStubs(stubDir);
addpath(fullfile(root, 'code', 'shared'), fullfile(root, 'code', 'mainPhase'));
addpath(stubDir, '-begin');   % LAST, so the stubs shadow the real functions
rehash path

fprintf('=== DRY RUN: main phase, stubbed display ===\n');

% ---- base workspace the entry point would have built ------------------
projectRoot = root; %#ok<NASGU>
window = 10; xCenter = 960; yCenter = 540;
screenXpixels = 1920; screenYpixels = 1080;
grey = 0.6184; black = [0 0 0]; white = 1; ifi = 1/60; %#ok<NASGU>
debug = 0; %#ok<NASGU>
SbjNo = str2double(subj); SbjNo_str = subj;
SubjectInfo = struct('SbjNo', SbjNo, 'Age', '25', 'Gender', 'm', ...
                     'Handedness', 'r', 'StartTime', 0); %#ok<NASGU>
sbj_folder_path = tempname; mkdir(sbj_folder_path);
% experimentalSettings_main reads the handoff from the subject folder, so put
% the pilot's there. It carries the OLD, wrong paletteHues on purpose.
copyfile(fullfile(P.dataDir, 'ChunkColorSetSampleTemp.mat'), sbj_folder_path);

h = load(fullfile(P.dataDir, 'ChunkColorSetSampleTemp.mat'));
ColorAssignment = h.ColorAssignment; ChunkConfig = h.ChunkConfig; %#ok<NASGU>
ChunkColorSet = h.ChunkColorSet; %#ok<NASGU>

% ---- the REAL options block, evaluated verbatim -----------------------
opts = optionsBlock(fullfile(root, 'r0013MainPhase.m'));
eval(opts);
ovf = fieldnames(overrides);
for iOv = 1:numel(ovf)
    eval(sprintf('%s = overrides.(ovf{iOv});', ovf{iOv}));
    fprintf('  OVERRIDE %s\n', ovf{iOv});
end
fprintf('  options block evaluated: Blocks=%d reps=%d/%d TrialNum-> ', ...
    Blocks, repsOneCue, repsTwoCue);

eyeTrack = struct('enabled', false, 'initialized', false);  % every helper no-ops

experimentalSettings_main
fprintf('%d, total %d trials\n', TrialNum, Blocks*TrialNum);

% ---- practice ---------------------------------------------------------
practiceRan = runPractice;
practiceSession = double(runPractice);
p = struct(); %#ok<NASGU>
tPrac = tic;
runPracticePhase
fprintf('  runPracticePhase completed in %.1f s of wall clock\n', toc(tPrac));

nG = sum(arrayfun(@(s) size(s.cells,1), practiceIntro));
PD = DesignMatrix_main;
fprintf('    %d trials run (%d guided + %d mixed)\n', size(PD,1), nG, practiceMixedTrials);
fprintf('    responses written on %d/%d trials\n', sum(PD(:,15) > 0), size(PD,1));
fprintf('    guided order matches spec: %s\n', ...
    tf(isequal(PD(1:nG,[3 6]), vertcat(practiceIntro.cells)*[1 0;0 1;0 0])));
fprintf('    mixed one-cue count: %d (asked for %d)\n', ...
    sum(PD(nG+1:end,6)==1), practiceMixedOneCue);
fprintf('    hue errors finite on every trial: %s\n', tf(all(isfinite(PD(:,24)))));

% ---- one real block ---------------------------------------------------
experimentalSettings_main            % regenerates the real design matrix
data_timing = zeros(Blocks*TrialNum, 14);
data_Colors = cell(Blocks, TrialNum);
allHueErrors = nan(Blocks*TrialNum, 1);
blockHueErrors = 0; %#ok<NASGU>

tBlk = tic;
for iBlock = 1
    interBlockScreen
    for trial = (iBlock*TrialNum)-(TrialNum-1) : iBlock*TrialNum
        encoding_main
        response_and_feedbackScreen_main
        DesignMatrix_main(trial, 13) = response;
        DesignMatrix_main(trial, 14) = ResponseCheck;
        DesignMatrix_main(trial, 15) = rt;
        DesignMatrix_main(trial, 17) = TargetPoolIdx;
        DesignMatrix_main(trial, 19) = firstCorner;
        DesignMatrix_main(trial, 20) = secondCorner;
        DesignMatrix_main(trial, 22) = targetHueDeg;
        DesignMatrix_main(trial, 24) = hueErrorDeg;
        data_Colors{iBlock, trial}.ItemVertices = TrialItemVertices;
        data_timing(trial, 1) = trial_onset;
        allHueErrors(trial) = hueErrorDeg;
    end
end
fprintf('  block 1 (%d trials) completed in %.1f s\n', TrialNum, toc(tBlk));

done = DesignMatrix_main(:,15) > 0;
fprintf('    responses on trials 1-%d only: %s\n', TrialNum, ...
    tf(all(done(1:TrialNum)) && ~any(done(TrialNum+1:end))));
fprintf('    every cued vertex held an item: %s\n', tf(all(arrayfun(@(t) ...
    ismember(DesignMatrix_main(t,19), data_Colors{1,t}.ItemVertices), 1:TrialNum))));
fprintf('    |hue error| <= 180 everywhere: %s\n', ...
    tf(all(abs(DesignMatrix_main(1:TrialNum,24)) <= 180)));

% ---- the CSV export path ---------------------------------------------
completedRows = DesignMatrix_main(:,15) > 0;
fprintf('    CSV would write %d rows of %d planned\n', ...
    sum(completedRows), numel(completedRows));

% ---- learning-phase settings -----------------------------------------
% Only its settings script changed (fixation sizing), but it reads
% fixationDiameterDeg and useDegreeSizing from the entry point, and a missing
% variable there would only show up in front of a participant.
fprintf('\n  learning phase settings:\n');
clearvars -except root P stubDir cleanupObj
window = 10; xCenter = 960; yCenter = 540;
screenXpixels = 1920; screenYpixels = 1080; windowRect = [0 0 1920 1080];
grey = 0.6184; black = [0 0 0]; white = 1; debug = 1;
projectRoot = root; SbjNo = 99; SbjNo_str = '99';
sbj_folder_path = tempname; mkdir(sbj_folder_path);
addpath(fullfile(root, 'code', 'learningPhase'));
addpath(stubDir, '-begin'); rehash path

lopts = optionsBlock(fullfile(root, 'r0013LearningPhase.m'));
eval(lopts);
experimentalSettings
fprintf('    ran clean. circleRadius %.1f px (%.2f deg), dotSize %.1f px\n', ...
    circleRadius, 2*circleRadius/screenCal.pxPerDeg, dotSizePix);
fprintf('    chunk vertices [%s] and [%s], rotation %d\n', ...
    num2str(ChunkCornerSet(1,:)), num2str(ChunkCornerSet(2,:)), rotationOffset);
hueErr = max(abs(mod(ColorAssignment.paletteHues - ...
    srgbToLabHue(ColorAssignment.ColorPool) + 180, 360) - 180));
fprintf('    paletteHues match the pool colours: %s (max %.2f deg off)\n', ...
    tf(hueErr < 1), hueErr);

fprintf('\nDRY RUN OK - no errors thrown.\n');
end

% =======================================================================
function s = tf(v)
if v, s = 'yes'; else, s = 'NO'; end
end

function txt = optionsBlock(entryFile)
% Everything between the OPTIONS banner and the line that closes it.
lines = strsplit(fileread(entryFile), newline);
starts = find(contains(lines, 'EXPERIMENT OPTIONS'), 1);
ends   = find(strncmp(lines(starts+1:end), '%% ===', 6), 1) + starts;
txt = strjoin(lines(starts+1:ends-1), newline);
end

function teardown(d)
warning('off', 'MATLAB:rmpath:DirNotFound');
rmpath(d); warning('on', 'MATLAB:rmpath:DirNotFound');
if exist(d, 'dir'), rmdir(d, 's'); end
rehash path
end

function writeStubs(d)
w = @(name, body) fclose(fopen(fullfile(d, [name '.m']), 'w')) + ...
    0*writeFile(fullfile(d, [name '.m']), body);

writeFile(fullfile(d,'GetSecs.m'), [ ...
 "function t = GetSecs()\n" ...
 "persistent c\n if isempty(c), c = 0; end\n c = c + 0.01;\n t = c;\nend\n"]);
writeFile(fullfile(d,'WaitSecs.m'), "function WaitSecs(varargin)\nend\n");
writeFile(fullfile(d,'Screen.m'), [ ...
 "function varargout = Screen(cmd, varargin)\n" ...
 "switch cmd\n" ...
 "  case 'Flip'\n    t = GetSecs;\n    varargout = {t, t, 0, 0, 0};\n" ...
 "  case 'OpenWindow'\n    varargout = {10, [0 0 1920 1080]};\n" ...
 "  otherwise\n    varargout = repmat({0}, 1, max(nargout,1));\n" ...
 "end\nend\n"]);
writeFile(fullfile(d,'KbCheck.m'), [ ...
 "function [d_, s_, k_] = KbCheck(varargin)\n" ...
 "k_ = zeros(1,256); k_(KbName('space')) = 1; d_ = 1; s_ = GetSecs;\nend\n"]);
writeFile(fullfile(d,'GetMouse.m'), [ ...
 "function [x, y, b] = GetMouse(varargin)\n" ...
 "persistent n\n if isempty(n), n = 0; end\n n = n + 1;\n" ...
 "x = 1000; y = 500;\n b = [mod(n,2)==1, 0, 0];\nend\n"]);
for nm = ["KbReleaseWait","KbStrokeWait","HideCursor","ShowCursor","ListenChar", ...
          "SetMouse","sca","DrawFormattedText","Priority","KbQueueRelease"]
    writeFile(fullfile(d, nm + ".m"), "function " + nm + "(varargin)\nend\n");
end
writeFile(fullfile(d,'KbName.m'), [ ...
 "function k = KbName(x)\n" ...
 "if ~ischar(x), k = 'key'; return; end\n" ...
 "switch lower(x)\n" ...
 "  case 'unifykeynames', k = [];\n" ...
 "  case 'escape', k = 27;\n  case 'space', k = 32;\n" ...
 "  case 'a', k = 65;\n  case 'd', k = 68;\n  case 'p', k = 80;\n" ...
 "  case 'y', k = 89;\n  case 'n', k = 78;\n" ...
 "  otherwise, k = 100;\nend\nend\n"]);
writeFile(fullfile(d,'GetKeyboardIndices.m'), "function i = GetKeyboardIndices()\ni = -1;\nend\n");
writeFile(fullfile(d,'calibrateScreen.m'), [ ...
 "function c = calibrateScreen(varargin)\n" ...
 "c = struct('pxPerMm',3.306,'distanceCm',65,'pxPerDeg',37.5072, ...\n" ...
 "  'screenWmm',580.7,'resolution',[1920 1080],'host','dryrun','date','');\nend\n"]);
end

function writeFile(f, body)
fid = fopen(f, 'w');
fprintf(fid, '%s', sprintf(strjoin(cellstr(body), '')));
fclose(fid);
end
