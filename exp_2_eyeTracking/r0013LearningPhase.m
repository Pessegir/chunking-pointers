% % 1. Define your path (Change this part )
% 
% 65
% my_ptb_path = 'C:\path\to\your\Psychtoolbox';
% % 2. Add PTB to the MATLAB path
% addpath(genpath(my_ptb_path));
% 
% % 3. NOW you can c    all your checker function
% status = checkPsychtoolbox(my_ptb_path);

% disp(status);

% Linux/Wayland workarounds. Applied only on Linux now, rather than left to a
% comment telling you to delete them: running them on Windows changes how
% Psychtoolbox manages the framebuffer, and that is a prime suspect for the
% first-trial-after-calibration colour oddity seen on the Windows lab machine.
if IsLinux
    setenv('WAYLAND_DISPLAY');
    Screen('Preference', 'ConserveVRAM', 2^19);
end

%%   
%%%% The Learning phase of the follow-up experiment (r0013) with TWO chunks %%%%
%
% Two chunks of three colours each, on non-overlapping hexagon vertices
% (chunk 1 on 1,2,4 and chunk 2 on 3,5,6). Six of the twelve pool colours are
% assigned to the chunks; the other six are never learned and are handed to the
% main phase as non-chunk material.

sca;                      % Close any open Psychtoolbox screen windows
close all;                % Close all figure windows
clear;                    % Clear all variables from workspace

cur_path = fileparts(mfilename('fullpath'));
% Experiment root - derived from this file's own location, so no editing needed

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

% --- Stimulus and display ----------------------------------------------
colorPalette = 'isoluminant'; % 'original'    = saturated r0012 pool (high discriminability)
                           % 'isoluminant' = CIE L*a*b* pool at constant lightness
                           %                 (20x less luminance variation, lower dE)
                           % The main phase inherits this through the handoff.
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

% --- Learning schedule -------------------------------------------------
% sbj_51 ran all 54 trials of the previous schedule at 50% and never reached
% criterion, yet showed a large chunk advantage in the main phase - and
% main-phase error was STILL falling at block 6 (rho = -0.26, p < 1e-4 over 252
% trials). So the chunks were partly learned but nowhere near asymptote, and the
% learning phase was both under-training and unable to detect what it did teach.
%
% Three changes:
%   nStudyTrials   12 -> 24. Twice the exposure before testing starts. Learning
%                  six colour-location pairs off two exposures each was thin,
%                  and the isoluminant palette is markedly harder to remember
%                  than the saturated pool the earlier version used - equal
%                  lightness removes a whole dimension the memory could use.
%   criterion      6 CONSECUTIVE correct per chunk, replacing "100% within a
%                  fixed window at fixed checkpoints". The old rule was
%                  unreachable in practice: not one checkpoint passed, so every
%                  participant simply ran the phase out.
%   restudy        an error holds the feedback display - which already shows the
%                  whole chunk at its vertices - for longer, so a failed
%                  retrieval is immediately followed by a real study
%                  opportunity rather than a 1 s glance.
nStudyTrials = 24;                % trials with the encoding display shown
nTestMax = 48;                    % ceiling on cue-only trials after that
learnStreakRequired = 6;          % consecutive correct PER CHUNK to finish
restudyDuration = 3.0;            % s the chunk is re-shown after an error
feedbackDuration = 1.0;           % s after a correct answer

%% =======================================================================


save_path = fullfile(projectRoot, 'data_r0013');
% Base save path - will store subject data (create 'data_r0013' folder if not already present)

getSubjectInfo            % Run script to get subject information (e.g., subject number)

createSubjectFolder       % Create a new folder for the subject to prevent data overwriting

% Background must match the palette's lightness, and must be known BEFORE the
% window opens. See code/shared/paletteBackground.m.
bgLevel = paletteBackground(colorPalette);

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
eyeTrack.filePrefix = 'LP';   % EDF name is <prefix><SbjNo>, max 8 chars
eyeTrack.msgGapMs = 2;        % minimum ms between EDF messages; see eyeTrackMessage.m
eyeTrack.hostDrawAOIs = false;% draw the item boxes on the Host operator display,
                              % so gaze can be watched against the positions that
                              % matter. Off by default: it is seven extra link
                              % commands per trial, and only useful when someone
                              % is actually watching the Host screen.
eyeTrack.driftCorrect = true; % drift check after the mid-phase break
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

ScreenSettings(2, 0, 1, [], bgLevel);  % Open a Psychtoolbox screen (3rd arg 1 skips sync tests)


%% Eye tracking | CONFIGURE, now that the window exists

% bgLevel goes in so the calibration screen sits on the same luminance as the task
eyeTrack = eyeTrackSetup(eyeTrack, window, screenXpixels, screenYpixels, SbjNo_str, ...
    'r0013 Meta Chunking - Learning Phase', bgLevel);

%% Experimental Setting Variables | Durations & Texts & Hexagon, Cue, Probe Settings - data allocation and design matrix

experimentalSettings         % Run script to load or define experimental settings

% Log the participant's rotated hexagon so gaze can be scored into AOIs offline
eyeTrackLogGeometry(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, hexRadius, ChunkConfig);
% Record the rig distances and size the calibrated region from the viewing
% distance. Must be here: screenCal does not exist until experimentalSettings*
% has run, and the area proportion must be set before the first calibration.
cameraDistanceCm = eyeTrackRigGeometry(eyeTrack, window, screenXpixels, ...
    screenYpixels, screenCal, bgLevel);


beginFromCue = nStudyTrials;         % trials up to here show the encoding screen
DesignMat = DesignMatrixr0013_lp(nStudyTrials, nTestMax);

data_LP2 = zeros(size(DesignMat,1), 7);  % Preallocate data matrix, one row per designed trial

accuracy_check = 0;          % set when both chunks reach the streak criterion
chunkStreak = zeros(1, 2);   % consecutive correct, per chunk
is_quit = 0;                 % Flag to indicate if the experiment should be terminated early


%%   
eyeTrackCalibrate(eyeTrack)

drawingIntro % Drawing - Introduction Page - Texts  
%}
% Start the main loop
for trial = 1:size(DesignMat,1)
    if is_quit == 1
        break
    end
    eyeTrackStatus(eyeTrack, 'LEARNING %d/%d  chunk %d  cue %d', trial, ...
        size(DesignMat,1), DesignMat(trial,2), DesignMat(trial,3));
    eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, dotSizePix);
    eyeTrackStart(eyeTrack)
    eyeTrackMessage(eyeTrack, 'TRIAL_START %d', trial);
    eyeTrackMessage(eyeTrack, 'CHUNK %d', DesignMat(trial,2));
    eyeTrackMessage(eyeTrack, 'CUE_INDEX %d', DesignMat(trial,3));
    eyeTrackMessage(eyeTrack, 'ENCODING_SHOWN %d', double(trial <= beginFromCue));

    encoding % encoding and cue screen
    discreteColorWheel % response screen ColorWheel
    feedback % Feedback screen

    eyeTrackMessage(eyeTrack, 'CUED_COLOR_INDEX %d', cuedColorIndex);
    eyeTrackMessage(eyeTrack, 'RESPONDED_COLOR_INDEX %d', respondedColorIndex);
    eyeTrackMessage(eyeTrack, 'TRIAL_CORRECT %d', ResponseCheck);
    eyeTrackMessage(eyeTrack, 'RESPONSE_RT %d', round(rt*1000));
    eyeTrackMessage(eyeTrack, 'TRIAL_END %d', trial);
    eyeTrackStop(eyeTrack)

    % Save data data in the matrix
    data_LP2(trial,1) = trial;
    data_LP2(trial,2) = ChunkRand;
    data_LP2(trial,3) = CueIndex;
    data_LP2(trial,4) = cuedColorIndex;
    data_LP2(trial,5) = respondedColorIndex;
    data_LP2(trial,6) = ResponseCheck;
    data_LP2(trial,7) = rt;

    % Break at the study/test transition - the natural seam, and the point at
    % which the task changes from recognition to recall.
    if trial == beginFromCue
        giveShortBreak
        eyeTrackCalibrate(eyeTrack)
        if eyeTrack.driftCorrect
            eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
        end
    end

    % Criterion: `learnStreakRequired` consecutive correct for EACH chunk,
    % counted among that chunk's own trials. Checked only once the cue-only
    % phase has begun - getting them right while the display is on screen shows
    % nothing about what has been learned.
    % The COUNTING is gated too, not just the check. Study trials show the
    % colours before the cue, so a correct answer there is reading, not recall;
    % counting them let a perfect participant satisfy the criterion at trial
    % `beginFromCue`+1 without ever answering from memory. Gated this way the
    % earliest possible finish is beginFromCue + 2*learnStreakRequired.
    if trial > beginFromCue
        if ResponseCheck == 1
            chunkStreak(ChunkRand) = chunkStreak(ChunkRand) + 1;
        else
            chunkStreak(ChunkRand) = 0;
        end
        accuracy_check = all(chunkStreak >= learnStreakRequired);
    end

    if mod(trial, 6) == 0
        save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP_']), 'data_LP2');
    end

    if accuracy_check == 1
        break
    end

end
ListenChar(0);
ShowCursor;
  
   
%% Saving data as .mat and .csv

% TRIM TO THE TRIALS ACTUALLY RUN.
%
% data_LP2 is preallocated to the full height of the design matrix (72 rows).
% Since the streak criterion can stop the phase early, the tail stays all-zero
% and used to be written out as if it were data. sbj_61 stopped at trial 61 and
% its CSV carried 11 phantom rows; because ResponseCheck is 0 in each, learning
% accuracy read 0.597 instead of the true 0.705, and any consumer of this file
% silently inherited that. This never showed up before v6x because the old
% fixed-checkpoint criterion never fired and the matrix always filled.
%
% Keyed on the trial number rather than `trial`, so it is also correct when the
% phase is quit early (is_quit) rather than completed at criterion.
nRun = find(data_LP2(:,1) > 0, 1, 'last');
if isempty(nRun), nRun = 0; end
if nRun < size(data_LP2, 1)
    fprintf('Learning phase stopped at trial %d; trimming %d unused rows before saving.\n', ...
        nRun, size(data_LP2,1) - nRun);
end
data_LP2 = data_LP2(1:nRun, :);

% Convert the matrix to a table with column names
dataTable = array2table(data_LP2, 'VariableNames', {'trial', 'ChunkRand', 'CueIndex', 'cuedColorIndex', ...
                                                    'respondedColorIndex', 'ResponseCheck', 'rt'});


% Export the table to a CSV file
writetable(dataTable, fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP.csv']));

% save to file in each block (in case the experiment does not finalize)
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP_']), 'data_LP2');


% Combine the structs into one and save the combined struct to a .mat file
SIandP.SubjectInfo = SubjectInfo;
SIandP.p = p;

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013SIandP.mat']), 'SIandP');

% Save the current workspace | Just in Case
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LP' '_workspace.mat']));

%% Eye tracking | close the EDF and pull it into the subject folder
% Runs after every behavioural save, so a tracker problem here cannot cost data.
eyeTrackCleanup(eyeTrack, sbj_folder_path);


%%                  Outro - Texts
WaitSecs(1);  


if is_quit ~= 1
    Screen('FillRect', window, grey);
    DrawFormattedText(window, P1Outro_text, 'center', 'center', black);
    Screen('Flip', window);
    
    WaitSecs(3);  
                                              
    % Wait for space key to proceed
    while true
        [keyIsDown, ~, keyCode] = KbCheck(-1); % keyCode is a logical array
        if keyIsDown && keyCode(space) % Check if space key is pressed
            break; % Exit loop if space is pressed
        end
        WaitSecs(0.01); % Small pause to reduce CPU usage
    end
    
    KbReleaseWait;
                
    sca;
end



