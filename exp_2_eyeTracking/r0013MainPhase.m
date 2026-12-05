% Linux/Wayland workarounds. Applied only on Linux now, rather than left to a
% comment telling you to delete them: running them on Windows changes how
% Psychtoolbox manages the framebuffer, and that is a prime suspect for the
% first-trial-after-calibration colour oddity seen on the Windows lab machine.
if IsLinux
    setenv('WAYLAND_DISPLAY');
    Screen('Preference', 'ConserveVRAM', 2^19);
end

%%%% The Main phase of the follow-up experiment (r0013) %%%%
%
% Each trial shows one of three encoding displays:
%   1  a learned chunk + three random non-chunk colours   (6 colours)
%   2  a learned chunk alone                              (3 colours)
%   3  three random non-chunk colours alone               (3 colours)
%
% crossed with one-cue and two-cue trials; on six-colour two-cue trials the
% second cue may stay within the cued triplet or cross to the other one.
% Colours, chunks and the participant's rotated vertices all come from the
% learning phase. See README.md.

cur_path = fileparts(mfilename('fullpath'));
addpath(cur_path);          % make setupPath visible
projectRoot = setupPath();  % put code/shared, code/learningPhase, code/mainPhase, stimuli on the path

%% =======================================================================
%  EXPERIMENT OPTIONS - everything you might change is in this one block.
%  See docs/ANALYSIS_PLAN.md for what each option does to the analyses.
%  =======================================================================

% --- Eye tracker -------------------------------------------------------
% Set FALSE to run the whole experiment without an EyeLink connected: no
% connection attempt, no calibration screens, every eye-tracking call becomes
% a no-op. Everything else - trials, timing, saving - is unchanged.
%
% Left TRUE for real data collection. Deliberately defaults to TRUE: running
% with it on and no tracker only costs a warning, but running a real
% participant with it off would silently lose their gaze data.
useEyeTracker = true;

% --- Display -----------------------------------------------------------
% --- Stimulus geometry ------------------------------------------------
% With useDegreeSizing = true the stimuli are sized in degrees of visual angle,
% which needs a one-off screen calibration (an on-screen credit card plus the
% viewing distance). The result is cached per machine and resolution.
useDegreeSizing = true;
recalibrateScreen = false;      % true forces the calibration to be redone
stimulusEccentricityDeg = 5.0;  % item distance from screen centre
stimulusDiameterDeg = 2.0;      % item size

% --- Rig distances. READ docs/READ_BEFORE_TAKING_PARTICIPANTS.md FIRST. ------
% Eye-to-monitor is FIXED BY THE RIG (chin rest + monitor mount) and must be
% identical for every participant: it sets pixels-per-degree, so it sets the
% angular size of every stimulus. Measure it once, enter it here, and do not
% change it mid-study. calibrateScreen aborts if the cached calibration
% disagrees by more than distanceToleranceCm, which is what stops a stale
% cache from silently mis-sizing a whole run of participants.
%
% Eye-to-CAMERA is the distance that may vary per participant, inside the
% Portable Duo's 42-62 cm (ideal 52). It scales apparent pupil size, which
% cancels from within-subject contrasts, and does not touch gaze geometry.
% eyeTrack.promptCameraDistance records it; it was never recorded for
% sbj_51/61/62 and cannot be recovered after a session.
viewingDistanceCm = 57;         % eye to monitor, cm. RIG CONSTANT.
distanceToleranceCm = 2;        % abort if the cached calibration differs by more
cameraDistanceCm = NaN;         % filled by eyeTrackRigGeometry once the window
                                % is open. Kept as a plain variable, not a p
                                % field, because experimentalSettings* runs more
                                % than once and rebuilds p each time.

% Fixation circle / cue size.
%
% The cue is a 60 deg wedge OF this circle, so the circle's size is what decides
% whether the cue can be read without looking straight at it. At the old
% hardcoded 20 px radius that is a ~1.07 deg disc at the pilot's calibration, and
% judging which of six directions a wedge that small points in, from 5 deg away,
% is not realistic. The result is that a participant has to hold gaze at centre
% to catch the cue at all - which defeats the free viewing the gaze analyses
% depend on, quite apart from what the instructions say.
%
% Sized in degrees now, like every other stimulus here. It was the one piece of
% geometry still hardcoded in pixels, so on any screen other than the pilot's it
% was silently the wrong angular size.
%
% 1.5 deg: about 40% larger than the old 1.07 deg, but well short of the 2.0 deg
% item diameter. 2.0 was tried and looked too heavy - the circle is on screen
% through the ITI baseline and the pre-encoding window, and a fixation target
% that large is both visually dominant and a poor one to fixate precisely. This
% is the one number to raise if the next pilot shows gaze still pinned to centre;
% if it is, the cue's SHAPE is the better lever anyway, since a radial pointer is
% more directionally legible than a wedge of the same area.
fixationDiameterDeg = 1.5;

fixationMode = 'baselineAndCue'; % where the fixation circle is drawn:
                           % 'baselineAndCue' = ITI + pre-encoding window (for the
                           %                    pupil baseline) AND the cue screens.
                           %                    The cue is a wedge OF the fixation
                           %                    circle, so without it the cue is hard
                           %                    to read. Absent during encoding,
                           %                    retention and the cue interval, which
                           %                    are the gaze measurement windows.
                           % 'baselineOnly'   = baseline windows only
                           % 'always'         = every interval
                           % 'never'          = nowhere
showHexagon = true;        % true  = hexagon outline visible in EVERY interval
                           % false = no hexagon at any point
usePlaceholders = true;   % neutral discs on the vertices with no colour,
                           % so 3-item and 6-item displays fill the same positions
placeholderColor = [0.45 0.45 0.45];   % only used when usePlaceholders is true

% The colour palette is NOT set here - it is inherited from the learning phase
% through the handoff, so the participant is tested on what they learned.

% --- Response ----------------------------------------------------------
responseMode = 'continuousWheel';   % 'twoAFC'          - target vs foil, a/d keys (default)
                           % 'colorWheel'      - 12 discrete segments
                           % 'continuousWheel' - full hue circle, gives signed
                           %                     angular error. Needs the
                           %                     isoluminant palette.

% Only used when responseMode = 'continuousWheel'.
continuousToleranceDeg = 30;      % |error| within this counts as correct, for
                                  % block accuracy and the practice criterion.
                                  % This is the SCORING tolerance: it defines the
                                  % saved ResponseCheck and everything analysis
                                  % does. Do not widen it to make a screen look
                                  % friendlier - use feedbackToleranceDeg below.
feedbackToleranceDeg = 60;        % |error| counted as correct in the number SHOWN
                                  % TO THE PARTICIPANT after practice. Nothing is
                                  % scored or saved with it.
                                  %
                                  % Why it exists. At the 30 deg scoring tolerance
                                  % sbj_61 was told "your accuracy was 38%" after
                                  % practice, having actually performed at 67% in
                                  % the main phase, with chance at 8.3% (1/12) and
                                  % chance |error| at 90 deg. A number that low
                                  % reads as failure and demotivates before the
                                  % session has started.
                                  %
                                  % 60 deg is two colour steps on the 12-colour
                                  % wheel - still well inside chance, and it
                                  % answers the question the participant is
                                  % actually asking ("was I in the right region of
                                  % the wheel?") rather than the stricter one the
                                  % analysis asks. Set equal to
                                  % continuousToleranceDeg to show the strict
                                  % number instead.
responseDeadline = 6;             % s allowed on the response screen before the
                                  % trial is abandoned. Bounds the worst case of a
                                  % session and stops a participant deliberating
                                  % their way out of a working-memory measurement.
                                  %
                                  % CALIBRATION NOTE. Applied to sbj_51's 252 RTs
                                  % this would have cut 12.7% of trials (p90 = 6.69 s),
                                  % which is high for a first pass. The timeout is
                                  % recorded, not silently dropped - RESPONSE_TIMEOUT
                                  % in the EDF, rt = responseDeadline, and hue fields
                                  % NaN - so the rate is measurable per participant and
                                  % this can be raised if it keeps biting.
continuousFeedback = 'none';      % 'none'      - blank hold, timing preserved
                                  % 'threshold' - correct/incorrect at the tolerance
                                  % 'deviation' - shows "Off by N deg"
                                  % 'none' is the default because per-trial error
                                  % feedback teaches the response mapping and can
                                  % shrink exactly the bias you want to measure.
                                  % Block-level mean deviation is still reported.

% --- Design size -------------------------------------------------------
% These three set the session length, so they live here rather than in
% experimentalSettings_main.m. TrialNum (the block size) is DERIVED:
% 4 one-cue cells * repsOneCue + 6 two-cue cells * repsTwoCue.
%
% At 6 / 3 / 5 that is a 42-trial block, 252 trials, 28.6% one-cue, and a
% session of roughly 75 minutes measured against the pilot's own per-trial
% timing. The previous 8 / 5 / 5 gave 400 trials and about 112 minutes, which
% is too long for an eye-tracking session - drift accumulated at 0.054 deg/min
% in the pilot, so a shorter session is better data as well as cheaper.
%
% The two rep counts are separate because one-cue and two-cue trials do
% different jobs. Two-cue trials carry the cue-pair contrasts (chunk->chunk,
% chunk->indep, indep->chunk, indep->indep) the behavioural analysis rests on.
% One-cue trials mainly stop the first cue being ignorable, and the pilot shows
% participants attend it comfortably (A1 .75, A2 .80, B1 1.00, C1 .80 against a
% .17 chance rate), so they can be thinner.
%
% Note the gaze analyses pool across cue count - during ISI 2 the participant
% cannot yet know whether a second cue is coming - so cutting one-cue trials
% costs the eye measures much less than it costs the per-cell response measures.
Blocks = 6;                       % main blocks
repsOneCue = 3;                   % per block, for each of the 4 one-cue cells
repsTwoCue = 5;                   % per block, for each of the 6 two-cue cells

calibrateEveryNBlocks = 1;        % full EyeLink calibration every Nth block.
                                  % 1 = every block, which is what this should
                                  % stay at. A drift check only applies a
                                  % TRANSLATIONAL offset measured from one point;
                                  % if a participant lifts off the chin rest and
                                  % repositions during the between-block break -
                                  % which the break invites - the mapping error
                                  % is not purely translational and gain and
                                  % rotation shift too. Nothing but a full
                                  % recalibration recovers that.
                                  %
                                  % This was briefly 2 to save ~5 min. Not worth
                                  % it: the trial-count cut already bought the
                                  % time, and the pilot's 1.56 deg systematic
                                  % offset is exactly the kind of damage this
                                  % prevents.

practiceAccuracyCriterion = [];   % advisory only. Practice no longer exits on
                                  % accuracy - both parts are fixed length - but
                                  % if the MIXED part comes in below this, a
                                  % warning is printed to the console so the
                                  % experimenter knows to re-explain before
                                  % starting real trials. [] picks a default for
                                  % the response mode (0.8 twoAFC, 0.6 wheels).

% --- Practice ----------------------------------------------------------
% Set FALSE to skip the practice phase entirely and go straight to block 1.
% Useful for a returning participant, or for testing the main phase without
% sitting through 44 trials. Real participants should always practise.
runPractice = true;

% Practice content ------------------------------------------------------
% Practice runs in two parts. PART 1 is guided: each stage below shows its text
% screen, waits for SPACE, then runs its trials, so every new thing is named
% before the participant meets it. PART 2 shuffles all the types together like
% the real task, and exists so the experimenter can watch and confirm the
% participant understood before real data starts.
%
% .cells is [EncodingType, CueCount, ChunkID] per trial:
%   EncodingType  1 = six colours (chunk + new), 2 = chunk only, 3 = new only
%   CueCount      1 or 2
%   ChunkID       1 or 2 to pin WHICH learned set appears, 0 for either.
%                 Only meaningful for EncodingType 1 and 2 - type 3 has no chunk.
%
% The order matters. Everything one-cue comes first, so the participant learns
% what the DISPLAY can be before the second cue is introduced at all - two new
% things at once is what makes a practice block confusing. They are never told
% about chunk-cued versus non-chunk-cued trials, so there is nothing to balance
% there.
%
% Stages that involve a learned chunk alternate ChunkID, so both chunks are
% practised and neither can be coasted on.
practiceIntro = struct('text', {}, 'cells', {});

practiceIntro(1).text = ['To start with: three colors.\n\n' ...
    'Three colored dots appear briefly, then disappear.\n' ...
    'A cue in the middle then points at one of the locations.\n' ...
    'Report the color that was there, using the color wheel.\n\n' ...
    'Press SPACE to try it.'];
practiceIntro(1).cells = [3 1 0; 3 1 0];

practiceIntro(2).text = ['Again three colors - but this time they are\n' ...
    'one of the chunks you learned earlier.\n\n' ...
    'The task is exactly the same.\n\n' ...
    'Press SPACE to continue.'];
practiceIntro(2).cells = [2 1 1; 2 1 2];

practiceIntro(3).text = ['Now six colors.\n\n' ...
    'Three of them are ALWAYS one of your chunks.\n' ...
    'The other three are new colors.\n\n' ...
    'Spot your chunk first - that way it costs you almost nothing to hold -\n' ...
    'and then keep the other three as well.\n' ...
    'Any of the six may be asked about.\n\n' ...
    'Press SPACE to continue.'];
practiceIntro(3).cells = [1 1 1; 1 1 2; 1 1 1; 1 1 2; 1 1 1; 1 1 2];

practiceIntro(4).text = ['One last thing.\n\n' ...
    'Sometimes a SECOND cue appears after the first one.\n' ...
    'When that happens, report the color at the SECOND cue,\n' ...
    'not the first one.\n\n' ...
    'Press SPACE to continue.'];
practiceIntro(4).cells = [3 2 0; 2 2 1; 1 2 1; 1 2 2; 1 2 1; ...
                          3 2 0; 2 2 2; 1 2 2; 1 2 1; 1 2 2];

practiceMixedText = ['That is everything.\n\n' ...
    'Now all of these are mixed together, in random order,\n' ...
    'exactly as they will be in the real experiment.\n\n' ...
    'Press SPACE to begin.'];
practiceMixedTrials = 24;         % part 2 length, fixed - it is meant to be watched
practiceHighlightTrials = 4;      % how many of the guided SIX-colour trials draw a
                                  % ring around the learned chunk while the display
                                  % is up. Spotting three learned colours among six
                                  % is the skill the six-colour condition depends on,
                                  % and it is hard with an isoluminant palette; this
                                  % teaches it explicitly instead of hoping it
                                  % emerges. Set 0 to disable.
practiceMixedOneCue = 9;          % one-cue trials among those 24, set DELIBERATELY
                                  % above the real 28.6%. Part 2 is where a
                                  % participant forms an expectation about how
                                  % often a second cue comes, and if one-cue
                                  % trials look rare they learn to wait for the
                                  % second cue and stop attending the first -
                                  % the one thing one-cue trials exist to
                                  % prevent. The error is safe in this direction
                                  % only: over-attending the first cue costs
                                  % nothing, under-attending it breaks the design.

recordPractice = false;           % practice is familiarisation, not data - its
                                  % trials are tagged PRACTICE and dropped from
                                  % every analysis. false skips the calibration
                                  % before it and the per-trial recording, so the
                                  % first calibration lands at block 1, right
                                  % before the first real trial.
% --- Luminance-only control block --------------------------------------
% Passive viewing of the same displays with no memory demand, run AFTER the main
% blocks. It is a MANIPULATION CHECK on the 3-vs-6 pupil contrast - if the same
% displays produce that difference with no memory demand, the difference is
% light, not load - not a per-condition reflex to subtract trial by trial.
luminanceControl.enabled = true;
luminanceControl.trials = 30;        % 15 six-colour + 15 three-colour. Was 60 spread
                                     % over all ten design cells, which estimated
                                     % nothing: the palette had already equated those
                                     % conditions to within 0.24%, and split-half
                                     % reliability came out 0.30 / 0.01 / -0.01.
                                     %
                                     % WHY 15 IS ENOUGH. This is a GROUP-level check
                                     % - "passive viewing of these displays produces
                                     % no 3-vs-6 pupil difference" - so its precision
                                     % scales with N, not with block length. From
                                     % sbj_51's per-trial SD (79.8 a.u.), 15 per group
                                     % at N=30 resolves the passive difference to ~15%
                                     % of the main-phase effect, which is enough to
                                     % rule out a light artefact. Going to 30 per group
                                     % buys 15% -> 10% and costs ~4 minutes from every
                                     % participant. Within one participant the check is
                                     % never decisive at any feasible length, so paying
                                     % for it per person is the wrong axis.
luminanceControl.holdDuration = 1.0; % fixation hold replacing the response screen

%% =======================================================================


save_path = fullfile(projectRoot, 'data_r0013');

getSubjectInfo

% Write into the folder the learning phase already created for this subject.
sbj_folder_path = resolveSubjectFolder(save_path, SbjNo_str);

% The palette was chosen in the learning phase and travels in the handoff. Peek
% at it before opening the window, because the background has to match its
% lightness and Psychtoolbox needs that at OpenWindow time.
handoffFile = fullfile(sbj_folder_path, 'ChunkColorSetSampleTemp.mat');
if ~isfile(handoffFile)
    error('r0013MainPhase:noHandoff', ...
        ['No learning-phase colour assignment found at\n    %s\n' ...
         'Run r0013LearningPhase.m for this subject first.'], handoffFile);
end
handoffPeek = load(handoffFile, 'ColorAssignment');
bgLevel = paletteBackground(handoffPeek.ColorAssignment.paletteName);

% Demographics were already typed in during the learning phase. Asking again lets
% the two records disagree, and they did for pilot sbj_88 (the age entered in the learning
% phase differed from the main-phase entry). The learning-phase answers win, because that is
% the session the participant was first characterised in; the main-phase entry is
% kept alongside so a genuine correction is not silently thrown away.
learnInfoFile = fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013SIandP.mat']);
if isfile(learnInfoFile)
    learnInfo = load(learnInfoFile, 'SIandP');
    if isfield(learnInfo, 'SIandP') && isfield(learnInfo.SIandP, 'SubjectInfo')
        LI = learnInfo.SIandP.SubjectInfo;
        SubjectInfo.SubjectInfoMainEntry = SubjectInfo;
        for fld = {'Age', 'Gender', 'Handedness'}
            if isfield(LI, fld{1}) && isfield(SubjectInfo, fld{1}) && ...
                    ~isequal(LI.(fld{1}), SubjectInfo.(fld{1}))
                fprintf(['NOTE: %s differs from the learning phase ' ...
                         '(''%s'' there, ''%s'' now). Using the learning-phase ' ...
                         'value.\n'], fld{1}, ...
                         string(LI.(fld{1})), string(SubjectInfo.(fld{1})));
            end
            if isfield(LI, fld{1})
                SubjectInfo.(fld{1}) = LI.(fld{1});
            end
        end
    end
end

%% Eye tracking | CONNECT, before the window opens
% EyelinkInit puts up EyelinkDummyModeDlg when no tracker is reachable. Run it
% here so that dialog is reachable - after the fullscreen stimulus window exists
% it is buried underneath and almost impossible to click.

eyeTrack.enabled = useEyeTracker;
eyeTrack.mode = 0;            % 1 = remote (RTABLER), 0 = chin rest (MTABLER)
eyeTrack.calibration = 'HV9'; % 'HV5' = 5-point, 'HV9' = 9-point
eyeTrack.sampleRate = 1000;   % requested from the tracker; falls back to 500 Hz if
                              % refused. The rate actually achieved is read back,
                              % stored here and logged into the EDF as SAMPLE_RATE.
eyeTrack.filePrefix = 'MN';   % EDF name is <prefix><SbjNo>, max 8 chars
eyeTrack.msgGapMs = 2;        % minimum ms between EDF messages. The pre-encoding
                              % burst overran the link and destroyed 94% of
                              % ITEM_POS in the pilot; see eyeTrackMessage.m.
eyeTrack.hostDrawAOIs = false;% draw the item boxes on the Host operator display,
                              % so gaze can be watched against the positions that
                              % matter. Off by default: it is seven extra link
                              % commands per trial, and only useful when someone
                              % is actually watching the Host screen.
eyeTrack.driftCorrect = true; % drift check after each calibration. NOTE: with
                              % calibrateEveryNBlocks = 1 this never fires at a
                              % block boundary - interBlockScreen only runs it
                              % when a block SKIPS calibration. Deliberate.
eyeTrack.calAreaDeg = [28.8 16.4];  % calibrated region, degrees (width height).
                              % Held constant in DEGREES across distances and
                              % rigs; eyeTrackRigGeometry converts it to the
                              % area proportion the tracker wants. This is the
                              % region sbj_51/61 were calibrated over, so at
                              % 57 cm on that rig it reproduces the old
                              % hardcoded 0.5 0.5 exactly.
eyeTrack.stimReachDeg = stimulusEccentricityDeg + stimulusDiameterDeg/2;
                              % how far the outermost stimulus reaches from
                              % centre. Warns if it comes within 1 deg of the
                              % edge of the calibrated region.
eyeTrack.promptCameraDistance = true;   % ask for, and log, eye-to-camera distance

eyeTrack = eyeTrackConnect(eyeTrack);

ScreenSettings(2, 0, 1, [], bgLevel); % 3rd arg 1 skips sync tests


%% Eye tracking | CONFIGURE, now that the window exists

% bgLevel goes in so the calibration and drift-correction screens sit on the same
% luminance as the task. They did not before, which put a systematic offset into
% every gaze coordinate.
eyeTrack = eyeTrackSetup(eyeTrack, window, screenXpixels, screenYpixels, SbjNo_str, ...
    'r0013 Meta Chunking - Main Phase', bgLevel);

%%

experimentalSettings_main

% Log the participant's rotated hexagon so gaze can be scored into AOIs offline
eyeTrackLogGeometry(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, hexRadius, ChunkConfig);
% Record the rig distances and size the calibrated region from the viewing
% distance. Must be here: screenCal does not exist until experimentalSettings*
% has run, and the area proportion must be set before the first calibration.
cameraDistanceCm = eyeTrackRigGeometry(eyeTrack, window, screenXpixels, ...
    screenYpixels, screenCal, bgLevel);


%% Practice Session
practiceRan = runPractice;      % runPracticePhase clears the flag when it finishes
practiceSession = double(runPractice);
runPracticePhase

% runPracticePhase overwrites DesignMatrix_main, and the second
% experimentalSettings_main call below regenerates it. Keep the practice record
% first - r0012 discarded it.
%
% Guarded on practiceRan: with runPractice = false, runPracticePhase is a no-op
% and DesignMatrix_main is still the REAL, unrun design matrix. Saving that as
% sbj_<ID>_practice.mat would put 252 empty trials in a file whose name says they
% are practice data.
if practiceRan
    DesignMatrix_practice = DesignMatrix_main;
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_practice']), 'DesignMatrix_practice');
end

experimentalSettings_main % This should stay here

%%          6| Preallocate fields in the data structure

data_timing = zeros(Blocks * TrialNum, 14); % Preallocate timing data matrix
data_Colors = cell(Blocks, TrialNum);
allHueErrors = nan(Blocks * TrialNum, 1);  % continuous mode only
blockHueErrors = 0;                        % filled per block, used by interBlockScreen

%%

drawingIntro_main
WaitSecs(0.5)

for iBlock = 1:Blocks

    % Errors from the block that just finished, for the between-block summary
    if iBlock > 1
        prevRows = ((iBlock-1)*TrialNum)-(TrialNum-1):((iBlock-1)*TrialNum);
        blockHueErrors = allHueErrors(prevRows);
        blockHueErrors = blockHueErrors(~isnan(blockHueErrors));
        if isempty(blockHueErrors), blockHueErrors = 0; end
    end

    interBlockScreen

    WaitSecs(1);
    for trial = (iBlock*TrialNum)-(TrialNum-1):iBlock*TrialNum

        eyeTrackStatus(eyeTrack, 'BLOCK %d/%d  TRIAL %d/%d  %s', iBlock, Blocks, ...
            trial, Blocks*TrialNum, cellLabel(DesignMatrix_main(trial,:)));
        eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, dotSizePix);
        eyeTrackStart(eyeTrack)
        eyeTrackMessage(eyeTrack, 'BLOCK %d', iBlock);
        eyeTrackMessage(eyeTrack, 'TRIAL_START %d', trial);

        encoding_main
        response_and_feedbackScreen_main

        eyeTrackMessage(eyeTrack, 'TRIAL_CORRECT %d', ResponseCheck);
        eyeTrackMessage(eyeTrack, 'RESPONSE_RT %d', round(rt*1000));
        eyeTrackMessage(eyeTrack, 'TARGET_COLOR_INDEX %d', TargetPoolIdx);
        eyeTrackMessage(eyeTrack, 'RESPONDED_COLOR_INDEX %d', respondedColorIndex);
        eyeTrackMessage(eyeTrack, 'TRIAL_END %d', trial);
        eyeTrackStop(eyeTrack)

        % A recalibration asked for at the pause screen ('p' then 'c') happens
        % HERE and only here. This is the one point inside a block where it is
        % safe: this trial's recording has been stopped, the tracker is idle, and
        % the next trial has not started - so EyelinkDoTrackerSetup is legal and
        % no trial's samples get split across a recording gap.
        %
        % No drift correction afterwards, deliberately: that matches what
        % interBlockScreen does when a block DOES calibrate, so a mid-block
        % recalibration leaves the tracker in the same state as a block-boundary
        % one rather than in a third, undocumented state.
        if recalRequested
            eyeTrackCalibrate(eyeTrack)
            eyeTrackMessage(eyeTrack, 'RECAL_MIDBLOCK %d', trial);
            recalRequested = false;
            % EyelinkDoTrackerSetup hands the window back in whatever state it
            % likes, so clear to the task background before the next trial draws.
            Screen('FillRect', window, grey);
            Screen('Flip', window);
            WaitSecs(0.5);
        end

        %%  Save Data | Saving data to the matrix for the current trial
        DesignMatrix_main(trial, 13) = response;
        DesignMatrix_main(trial, 14) = ResponseCheck;
        DesignMatrix_main(trial, 15) = rt;
        DesignMatrix_main(trial, 17) = TargetPoolIdx;
        DesignMatrix_main(trial, 18) = respondedColorIndex;
        DesignMatrix_main(trial, 19) = firstCorner;      % cued vertex, links to gaze AOIs
        DesignMatrix_main(trial, 20) = secondCorner;
        if strcmp(responseMode, 'twoAFC')
            DesignMatrix_main(trial, 21) = FoilPoolIdx;
        else
            DesignMatrix_main(trial, 21) = NaN;
        end
        if strcmp(responseMode, 'continuousWheel')
            DesignMatrix_main(trial, 22) = targetHueDeg;
            DesignMatrix_main(trial, 23) = respondedHueDeg;
            DesignMatrix_main(trial, 24) = hueErrorDeg;
        else
            DesignMatrix_main(trial, 22:24) = NaN;
        end

        data_Colors{iBlock, trial}.EncodingType = EncodingType;
        data_Colors{iBlock, trial}.ChunkID = ChunkID;
        data_Colors{iBlock, trial}.NonChunkSet = NonChunkSet;
        data_Colors{iBlock, trial}.EncodingColorIndexes = EncodingColorIndexes;
        data_Colors{iBlock, trial}.EncodingColors = EncodingColorMatrix;
        data_Colors{iBlock, trial}.NonChunkColors_trial = NonChunkColors_trial;

        % Item identifiers - the link to the eye-tracking AOIs
        data_Colors{iBlock, trial}.ItemVertices = TrialItemVertices;
        data_Colors{iBlock, trial}.ItemPoolIdx = TrialItemPoolIdx;
        data_Colors{iBlock, trial}.ItemIsChunk = TrialItemIsChunk;
        data_Colors{iBlock, trial}.ChunkCorners = ChunkTripletCorners;
        data_Colors{iBlock, trial}.NonChunkCorners = NonChunkCorners;
        data_Colors{iBlock, trial}.FirstCueVertex = firstCorner;
        data_Colors{iBlock, trial}.SecondCueVertex = secondCorner;
        data_Colors{iBlock, trial}.FirstCuePoolIdx = FirstCuePoolIdx;
        data_Colors{iBlock, trial}.SecondCuePoolIdx = SecondCuePoolIdx;
        data_Colors{iBlock, trial}.TargetPoolIdx = TargetPoolIdx;
        data_Colors{iBlock, trial}.encodingLuminance = encodingLuminance;
        data_Colors{iBlock, trial}.retentionLuminance = retentionLuminance;
        data_Colors{iBlock, trial}.luminanceDelta = luminanceDelta;
        if strcmp(responseMode, 'continuousWheel')
            data_Colors{iBlock, trial}.targetHueDeg = targetHueDeg;
            data_Colors{iBlock, trial}.respondedHueDeg = respondedHueDeg;
            data_Colors{iBlock, trial}.hueErrorDeg = hueErrorDeg;
            data_Colors{iBlock, trial}.wheelRotation = wheelRotation;
            data_Colors{iBlock, trial}.mouseTrace = mouseTrace;
            allHueErrors(trial) = hueErrorDeg;
        end
        data_Colors{iBlock, trial}.dotLuminances = dotLuminances;

        data_Colors{iBlock, trial}.FirstCue = FirstCue;
        data_Colors{iBlock, trial}.SecondCue = SecondCue;
        data_Colors{iBlock, trial}.FirstCueColor = FirstCueColor;
        data_Colors{iBlock, trial}.SecondCueColor = SecondCueColor;
        data_Colors{iBlock, trial}.TargetColor = TargetColor;
        data_Colors{iBlock, trial}.FoilColor = FoilColor;
        if strcmp(responseMode, 'twoAFC')
            data_Colors{iBlock, trial}.FoilPoolIdx = FoilPoolIdx;
            data_Colors{iBlock, trial}.TargetProbeSide = Orderrand;
        end

        data_timing(trial, 1) = trial_onset;
        data_timing(trial, 2) = NaN;
        data_timing(trial, 3) = encoding_onset;
        data_timing(trial, 4) = ISI_onset_I;
        data_timing(trial, 5) = firstcue_onset;
        data_timing(trial, 6) = ISI_onset_II;
        data_timing(trial, 7) = secondcue_onset;   % NaN on one-cue trials
        data_timing(trial, 8) = ISI_onset_III;
        data_timing(trial, 9) = startResp;
        data_timing(trial, 10) = endResp;
        data_timing(trial, 11) = feedback_Onset;
        data_timing(trial, 12) = ITI_onset;
        data_timing(trial, 13) = trial;
        data_timing(trial, 14) = SbjNo;
    end
    %%  Save Data | Saving each block as .mat (in case the experiment does not finalize)
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'b_' num2str(iBlock)]),'DesignMatrix_main')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'Tb_' num2str(iBlock)]),'data_timing')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'Cb_' num2str(iBlock)]),'data_Colors')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_workspace.mat']));

end

%%  Save Data | Transform whole matrix to .csv

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_total' ]),'DesignMatrix_main')
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_timing_total']),'data_timing')


% Column names

columnNames = {'Block', 'Trial', 'EncodingType', 'ChunkID', 'NonChunkSet', 'CueCount', ...
    'FirstCueTarget', 'FirstCueIndex', 'SecondCueTarget', 'SecondCueIndex', ...
    'TransitionType', 'TargetProbe', 'Response', 'ResponseCheck', 'RT', 'ID', ...
    'TargetColorIndex', 'RespondedColorIndex', 'FirstCueVertex', 'SecondCueVertex', ...
    'FoilColorIndex', 'TargetHueDeg', 'RespondedHueDeg', 'HueErrorDeg'};

% Export only the trials that actually ran.
%
% DesignMatrix_main is preallocated to Blocks*TrialNum and prefilled with the
% condition codes for every planned trial, so exporting it whole writes rows that
% look like real trials but have no response. Pilot sbj_88's CSV has 400 rows for
% 151 completed trials, and anything that loads it without checking picks up 249
% phantom trials. Column 15 is RT, which is only written once a response exists.
completedRows = DesignMatrix_main(:, 15) > 0;
if ~all(completedRows)
    fprintf('CSV: writing %d completed trials of %d planned.\n', ...
        sum(completedRows), numel(completedRows));
end

% Convert matrix to table
dataTable = array2table(DesignMatrix_main(completedRows, :), 'VariableNames', columnNames);

% Export the table to a CSV file
writetable(dataTable, fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_total.csv']));

% Save the current workspace | Just in Case
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_workspace.mat']));

% Save the all color info used in each trial
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'ColorMeta']),'data_Colors')

%% Save Data | Subject info and parameters
% Deliberately a DIFFERENT filename from the learning phase's
% sbj_<ID>_r0013SIandP.mat, which must not be overwritten - it holds the
% learning-phase parameters for the same participant.
SIandP_main.SubjectInfo = SubjectInfo;
SIandP_main.p = p;
SIandP_main.eyeTrack = eyeTrack;                 % incl. .edfFile, so gaze joins to behaviour
SIandP_main.ColorAssignment = ColorAssignment;   % this participant's colour split
SIandP_main.ChunkConfig = ChunkConfig;           % their rotated vertices
SIandP_main.columnNames = columnNames;
SIandP_main.responseMode = responseMode;
SIandP_main.luminanceControl = luminanceControl;
SIandP_main.date = datestr(now);

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013MainSIandP.mat']), 'SIandP_main');

%% Optional luminance-only control block (runs after the main task)
runLuminanceControl

%% Eye tracking | close the EDF and pull it into the subject folder
% Runs after every behavioural save, so a tracker problem here cannot cost data.
eyeTrackCleanup(eyeTrack, sbj_folder_path);

%%                  Outro - Texts
WaitSecs(2);

Screen('FillRect', window, grey);
DrawFormattedText(window, P2Outro_text, 'center', 'center', black);
Screen('Flip', window);

WaitSecs(2);

% Wait for space key to proceed
while true
    [keyIsDown, ~, keyCode] = KbCheck(-1); % keyCode is a logical array
    if keyIsDown && keyCode(space) % Check if space key is pressed
        break; % Exit loop if space is pressed
    end
    WaitSecs(0.01); % Small pause to reduce CPU usage
end

KbReleaseWait;

%% Clean Screen
ListenChar(0);   % restore keyboard input to MATLAB
ShowCursor;
sca
