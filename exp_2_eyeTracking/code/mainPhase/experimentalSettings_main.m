%% Experimental Setting Variables | Durations
%
% ISI 1 (retention) is 0.8 s and ISI 2 (the cue interval) is 1.4 s. They were
% both 0.8 s originally, briefly both 1.4 s, and now differ on purpose:
%
%   ISI 1 stays at 0.8 s. It is the standard retention interval for this
%   paradigm - Zhang & Luck (2008), whose continuous-report method this uses,
%   ran 900 ms - and it matches exp_1 and exp_2, so the behavioural comparison
%   with the non-eye-tracking version holds. No measure needs it longer: the
%   load-related pupil response is driven by the encoding display and already
%   has 2.0 s of encoding plus 0.8 s of retention to develop before cue 1.
%
%   ISI 2 is 1.4 s because the primary test lives here. Retro-cue gaze and
%   microsaccade biases toward a SINGLE cued location run ~200-600 ms post-cue,
%   which 800 ms covers - but the pointer prediction is that the cue unpacks a
%   SET of three. Under free viewing that needs a sequence: ~200 ms saccade
%   latency plus ~250 ms fixation per location, so ~900 ms to observe two and
%   ~1300 ms for all three. 800 ms would clip exactly the evidence that
%   separates whole-chunk from item-specific retrieval. The cue-evoked pupil
%   response also peaks 0.7-1.5 s in, which 800 ms truncates.
%
%   A 1.4 s window contains an 800 ms one, so the first 800 ms can still be
%   analysed on its own for comparison with the literature. The reverse is not
%   recoverable.
preEncodingDuration = 0.5;           % Fixation held before encoding (was defined but unused in r0012)
encodingDuration = 2;                % Duration of the encoding phase
retentionDuration = 0.8;             % ISI 1. Standard retention interval; see above
cueIntervalDuration = 1.4;           % ISI 2, between the two cues. Was 0.8; see above
interStimulusInterval = 0.2;         % Feedback screen duration (historical name)
firstCueDuration = 0.15;             % Duration of the first cue
secondCueDuration = 0.15;            % Duration of the second cue
interTrialInterval = 1;              % Time between trials, and the next trial's pupil baseline

% ISI 3, between the second cue and the response screen, is still zero. That is a
% deliberate choice recorded in docs/ANALYSIS_PLAN.md (Analysis D was dropped
% because of it) and it was NOT changed here. Worth revisiting: with the response
% screen appearing the instant the second cue ends, the post-second-cue window is
% immediately contaminated by the wheel and the mouse, so there is no clean
% retrieval window after the cue that actually determines the answer.

%% Experimental Setting Variables | Texts

BlockStarts_text = '\n\n\n Press the SPACE key to start the block.';

P2Outro_text = ['The end of the experiment!' ...
    '\n Thank you for your participation.'...
    '\n\n\n Press space to quit!'];

% Compose instruction text up to the bold part
P2Instruction_welcome = ['Welcome to the main phase of the experiment!\n\n'...
    'Please read the instructions carefully!'];

% The old wording read "Focus on the fixation point and try to memorize the
% colors visually." That instructed participants to hold fixation, and pilot
% sbj_88 did exactly that: 96.5% of every cue interval within 1.5 deg of centre,
% and zero fixations on the probed location across 151 trials. It removed the
% "looking at nothing" measure the gaze analyses are built on, and it also
% contradicted this file's own comment further down that gaze is not restricted.
% The fixation circle itself is unchanged - it still standardises where the eyes
% are for the pupil baseline and still carries the cue wedge - participants are
% simply no longer told to stare at it.
% The display structure is stated explicitly. It used to say only that "some of
% them will be the color sets you have just learned" - vague enough that a
% participant could spend the first block working out the rules instead of doing
% the task. They already know the two sets from the learning phase, so nothing is
% given away by describing the displays; what stays unstated is what any of it is
% FOR, and that every colour is equally likely to be probed is worth saying
% outright so nobody selectively drops the unfamiliar ones.
P2Instruction_text_part1 = sprintf(['You will see either three or six colors on the screen.\n' ...
    'They stay on the screen for %s seconds.\n\n' ...
    'When THREE appear, they are either one of the chunks (the sets of\n' ...
    'three colors) you have just learned, or three new colors.\n' ...
    'When SIX appear, three of them are always one of your chunks\n' ...
    'and the other three are new.\n\n' ...
    'Keep ALL of the colors in mind-any one of them may be asked about.\n\n' ...
    'Try to memorize the colors visually.\n' ...
    'Avoid verbalizing the colors-it may reduce your performance.\n\n' ...
    'You may move your eyes freely-there is no need to hold your gaze\n' ...
    'in one place, and looking around will not count against you.\n\n' ...
    'Later, you will be asked to recall a color from a specific location.\n' ...
    'This location will be shown briefly with a cue (150 ms).\n'], num2str(encodingDuration));

% Bold part to highlight separately
P2Instruction_boldPart = 'If a second cue appears, report the color indicated by the second cue.\n\n';

% Final line
P2Instruction_text_end = 'Press the SPACE key to begin.';

% The operator line is deliberately last and set apart: the participant reads
% the top, the experimenter needs the bottom. 'c' schedules a recalibration for
% the end of the current trial - see response_and_feedbackScreen_main.m and the
% hook in r0013MainPhase.m's trial loop.
pauseScreen = ['\nYou paused the experiment, please try not to wait here much!' ...
    '\nIf you think there is a problem, please contact with the experimenter.' ...
    '\n\nIf not, the experiment will continue when you press the space' ...
    '\n\n\n(experimenter: press C to recalibrate after this trial)'];

P2Instruction_practice = ['Welcome to the practice session of the experiment!\n\n'...
    'Please read the instructions carefully!'];

LumControl_text = ['Last part.\n\n' ...
    'You will see the same colour displays once more,\n' ...
    'but this time there is nothing to remember and nothing to answer.\n\n' ...
    'Just keep your eyes on the dot in the middle and watch.\n\n' ...
    'Press the SPACE key to begin.'];

P2Feedback_Correct = 'Nice!';
P2Feedback_Incorrect = 'Incorrect!';

%% Experimental Setting Variables | Hexagon, Cue, Probe Settings

% Stimulus geometry in DEGREES of visual angle when a screen calibration is
% available, so the display is physically the same on any monitor at any
% viewing distance. Falls back to the old screen-fraction sizing otherwise.
%   5 deg eccentricity / 2 deg items reproduces the geometry the code had at
%   1920 px on a 53 cm screen at 60 cm, and sits in the usual VWM range.
%   Adjacent items end up 5.06 deg apart, which clears the Bouma crowding
%   limit (~0.5 x eccentricity = 2.5 deg) comfortably.
if useDegreeSizing
    screenCal = calibrateScreen(window, screenXpixels, screenYpixels, grey, black, white, ...
                                fullfile(projectRoot, 'calibration'), recalibrateScreen, ...
                                viewingDistanceCm, distanceToleranceCm);
    hexRadius = stimulusEccentricityDeg * screenCal.pxPerDeg;
else
    screenCal = [];
    hexRadius = screenXpixels /10;  % r, Radius of the hexagon
end
numSides = 6; % Number of sides for our polygon | In this experiment we need six colors, so a hexagon

anglesDeg = linspace(0, 360, numSides + 1) + 30;
% Angles at which our polygon vertices will be. Starts at zero
% then equally space vertex endpoints around the edge of a circle. The extra
% angle ensures that the last point matches the first, closing the polygon.
% Rotates the hexagon by 30 degrees, aligning its flat sides with the vertical axis.

anglesRad = anglesDeg * (pi / 180); % Convert angles from degrees to radians

% These points will be used as indexes of the colors
yPosVector = sin(anglesRad) .* hexRadius + yCenter; % 1x7 double, Y coordinates of the polygon points
xPosVector = cos(anglesRad) .* hexRadius + xCenter; % 1x7 double, X coordinates of the polygon points

PolyColor = black; % Set the color of the polygon to black
PolyLineWidth = 0.5; % Width of the lines for our frame

% Define circle parameters for fixation point
% Radius in pixels, derived from fixationDiameterDeg when a screen
% calibration exists so the cue is the same angular size on any monitor.
if useDegreeSizing && ~isempty(screenCal)
    circleRadius = fixationDiameterDeg * screenCal.pxPerDeg / 2;
else
    circleRadius = 20;   % legacy fallback, screen-fraction sizing
end
lineWidth = 2; % Width of the black outline in pixels
black = [0, 0, 0]; % RGB for black

% Define the bounding rectangle for the circle
circleRect = [xCenter - circleRadius, yCenter - circleRadius, ...
              xCenter + circleRadius, yCenter + circleRadius];

% Fixation point. Gaze is not restricted, so the fixation circle is only there
% to standardise where the eyes are when the pupil baseline is measured, and to
% make the cue readable. Showing it during retention would make it an attractor
% competing with the remembered item locations, which is exactly what the
% "looking at nothing" analysis needs to be free of.
%
% NOTE the cue is drawn as a 60 deg wedge of the fixation circle itself
% (FillArc on circleRect). Without the circle outline around it, the cue is a
% black shape floating in space and it is hard to see which vertex it points at
% - which is why 'baselineAndCue' is the default rather than 'baselineOnly'.
switch fixationMode
    case 'always'
        fixBaseline = true;  fixCue = true;  fixTrial = true;
    case 'baselineAndCue'
        fixBaseline = true;  fixCue = true;  fixTrial = false;
    case 'baselineOnly'
        fixBaseline = true;  fixCue = false; fixTrial = false;
    case 'never'
        fixBaseline = false; fixCue = false; fixTrial = false;
    otherwise
        error('experimentalSettings_main:fixationMode', ...
              ['fixationMode must be ''always'', ''baselineAndCue'', ''baselineOnly'' ' ...
               'or ''never'', got ''%s''.'], fixationMode);
end

if ~fixCue
    fprintf(['NOTE: fixationMode = ''%s'' leaves the cue wedge without its circle\n' ...
             '      outline, which makes it hard to see which vertex is cued.\n' ...
             '      Use ''baselineAndCue'' unless that is deliberate.\n'], fixationMode);
end

KbName('UnifyKeyNames'); % Standardize key naming across operating systems

ESC = KbName('ESCAPE'); % Define the escape key as 'ESC'
leftKey = KbName('a'); % Define the left action key as 'a'
rightKey = KbName('d'); % Define the right action key as 'd'
space = KbName('space'); % Define the spacebar key as 'space'
pauseKey = KbName('p'); % Define the pause action key as 'p'
recalKey = KbName('c'); % At the pause screen only: ask for a recalibration.

% Set by the pause screen, honoured by the trial loop AFTER the trial's
% recording has been stopped. It must not happen mid-trial: eyeTrackStart /
% eyeTrackStop bracket each trial, EyelinkDoTrackerSetup is invalid while
% recording, and stopping and restarting recording inside a trial would put a
% gap in the middle of an epoch the analysis reads as contiguous.
recalRequested = false;

if ~debug
    HideCursor(); %Hide the mouse cursor in the experiment, if debug 1
    % ListenChar(2) stops keypresses from being echoed into the MATLAB editor
    % or command window during the experiment. Without it, responses typed on
    % a/d land in whatever file is open. r0013MainPhase.m calls ListenChar(0)
    % at the end to restore normal input; sca also restores it if the script
    % is interrupted.
    ListenChar(2);
end

keyboardIndex = -1; % default -1 (all keyboards); For external keyboards, check GetKeyboardIndices then assign a value from that array
keyboardIndices = GetKeyboardIndices;

%% Experimental Setting Variables | Conditions

% Ten design cells, crossing the encoding display (chunk+nonchunk / chunk only /
% nonchunk only) with the cue structure (one-cue / two-cue within / two-cue
% across). See DesignMatrixMainr0013.m for the full column spec.

% Advisory practice threshold, printed to the console if the mixed part of
% practice falls below it. Chance is 50% for twoAFC but only ~17% for the
% continuous wheel at a 30 deg tolerance and ~8% for the 12-segment wheel, so a
% single 0.8 threshold would flag nearly every wheel participant.
if isempty(practiceAccuracyCriterion)
    if strcmp(responseMode, 'twoAFC')
        practiceAccuracyCriterion = 0.8;
    else
        practiceAccuracyCriterion = 0.6;
    end
end

% Blocks, repsOneCue and repsTwoCue are set in the EXPERIMENT OPTIONS block of
% r0013MainPhase.m - they are the knobs that decide session length, so they live
% where the other knobs live. TrialNum (the block size) is DERIVED from the two
% rep counts and must not be set by hand.
if ~exist('Blocks', 'var') || ~exist('repsOneCue', 'var') || ~exist('repsTwoCue', 'var')
    error('experimentalSettings_main:design', ...
        ['Blocks, repsOneCue and repsTwoCue must be set before this script runs.\n' ...
         'They belong in the EXPERIMENT OPTIONS block of r0013MainPhase.m.']);
end

[DesignMatrix_main, TrialNum] = DesignMatrixMainr0013(Blocks, repsOneCue, repsTwoCue, SbjNo);

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_DesignMatrixDefault_main']),'DesignMatrix_main')

%% Experimental Setting Variables | Chunk, Triplet Settings

% Everything about this participant's colors and geometry comes from the
% learning phase. Load the copy inside the subject folder rather than the
% scratch copy at the experiment root, so a stale root file cannot be picked up.
handoffFile = fullfile(sbj_folder_path, 'ChunkColorSetSampleTemp.mat');
if ~isfile(handoffFile)
    error('experimentalSettings_main:noHandoff', ...
        ['No learning-phase color assignment found at\n    %s\n' ...
         'Run r0013LearningPhase.m for this subject first.'], handoffFile);
end
handoff = load(handoffFile);

ChunkColorSet = handoff.ChunkColorSet;          % 1x2 cell of 3x3 - the learned chunks
ColorAssignment = handoff.ColorAssignment;      % color split, incl. the non-chunk pool
ChunkConfig = handoff.ChunkConfig;              % this participant's rotated vertices

% Participant-specific vertices - must NOT be hardcoded here
ChunkCornerSet = ChunkConfig.ChunkCornerSet;    % 2x3
GapsCornerSet = ChunkConfig.GapsCornerSet;      % 2x3

NonChunkColors = ColorAssignment.NonChunkColors; % 6x3, never learned
ColorPool = ColorAssignment.ColorPool;           % 12x3, canonical order
chunkIdx = ColorAssignment.chunkIdx;             % 2x3 pool indices, row = chunk
nonChunkIdx = ColorAssignment.nonChunkIdx;       % 1x6 pool indices

% Hue circle metadata - only present for the isoluminant palette
if isfield(ColorAssignment, 'paletteHues')
    paletteHues = ColorAssignment.paletteHues;
    paletteLstar = ColorAssignment.paletteLstar;
    paletteCstar = ColorAssignment.paletteCstar;
else
    paletteHues = []; paletteLstar = []; paletteCstar = [];
end

% Re-derive the hues from the pool colours rather than trusting the handoff.
% A handoff written by the pre-2026-08-17 learning phase carries paletteHues in
% the palette file's linear order, which is NOT the pool order - pool index i
% could be up to 180 deg from paletteHues(i), and every continuous-wheel trial
% was then scored against the wrong hue (pilot sbj_88: 81.5% recorded as 16.6%).
% Measuring the hue from the colour that will actually be drawn is correct
% whatever the handoff says, so an old handoff is repaired here rather than
% silently reused. See code/shared/srgbToLabHue.m.
if ~isempty(paletteHues)
    huesFromHandoff = paletteHues(:);
    paletteHues = srgbToLabHue(ColorPool);
    drift = abs(mod(huesFromHandoff - paletteHues + 180, 360) - 180);
    if max(drift) > 1
        fprintf(['NOTE: this participant''s handoff carries mis-ordered palette ' ...
                 'hues (max %.0f deg off).\n      Recomputed from the pool ' ...
                 'colours. Their learning-phase data is unaffected - that phase\n' ...
                 '      scores by colour index, not by hue.\n'], max(drift));
    end
end

% The continuous wheel scores angular error on a hue circle, which only exists
% for the isoluminant palette. Refuse it early rather than collecting
% uninterpretable data.
if strcmp(responseMode, 'continuousWheel') && isempty(paletteHues)
    error('experimentalSettings_main:continuousWheelPalette', ...
        ['responseMode ''continuousWheel'' needs the isoluminant palette - the\n' ...
         'original pool has no hue circle, so angular error is undefined.\n' ...
         'This participant learned the ''%s'' palette. Either run the learning\n' ...
         'phase with colorPalette = ''isoluminant'', or use ''twoAFC'' / ''colorWheel''.'], ...
         ColorAssignment.paletteName);
end

% 12x1 cell of the whole pool, used by the color wheel response mode and for
% looking up which pool color a response corresponds to.
ColorCells = num2cell(ColorPool, 2);

% Number of dots and their properties
dotNumber = 3;
if useDegreeSizing
    dotSizePix = stimulusDiameterDeg * screenCal.pxPerDeg;
else
    dotSizePix = hexRadius*2/5;   % Size of each dot in pixels
end
colorWheelRadius = hexRadius / 2;

% Neutral placeholder colour, used only when usePlaceholders is true.
% Default is matched to the background so it is luminance-neutral; make it
% darker (e.g. [0.25 0.25 0.25]) if you want the positions visibly marked.
% See docs/ANALYSIS_PLAN.md - visible and luminance-neutral pull against
% each other.
if ~exist('placeholderColor', 'var')
    placeholderColor = [0.45 0.45 0.45];
end

% Record the display options alongside the data
p.showHexagon = showHexagon;
p.usePlaceholders = usePlaceholders;
p.placeholderColor = placeholderColor;
p.colorPalette = ColorAssignment.paletteName;
p.preEncodingDuration = preEncodingDuration;
p.screenCal = screenCal;
p.viewingDistanceCm = viewingDistanceCm;   % rig constant, eye to monitor
p.cameraDistanceCm = cameraDistanceCm;     % eye to camera; NaN until
                                           % eyeTrackRigGeometry has run
p.fixationMode = fixationMode;
p.continuousToleranceDeg = continuousToleranceDeg;
p.feedbackToleranceDeg = feedbackToleranceDeg;   % display only; scores nothing
p.responseDeadline = responseDeadline;   % defines which trials the analysis may keep
p.continuousFeedback = continuousFeedback;
p.practiceAccuracyCriterion = practiceAccuracyCriterion;
p.recordPractice = recordPractice;
p.practiceIntro = practiceIntro;
p.practiceMixedTrials = practiceMixedTrials;
p.practiceMixedOneCue = practiceMixedOneCue;
p.responseMode = responseMode;
p.Blocks = Blocks;
p.TrialNum = TrialNum;
p.repsOneCue = repsOneCue;
p.repsTwoCue = repsTwoCue;

% Interval durations define every analysis window, so record them with the data
p.durations = struct( ...
    'preEncoding', preEncodingDuration, ...
    'encoding', encodingDuration, ...
    'retention', retentionDuration, ...
    'firstCue', firstCueDuration, ...
    'cueInterval', cueIntervalDuration, ...
    'secondCue', secondCueDuration, ...
    'feedback', interStimulusInterval, ...
    'iti', interTrialInterval);
p.luminanceControl = luminanceControl;
