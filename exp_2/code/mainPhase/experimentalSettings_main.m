%% Experimental Setting Variables | Durations
preEncodingCueDuration = 0.3;        % Duration of the pre-encoding phase
encodingDuration = 2;                % Duration of the encoding phase
retentionDuration = 0.8;             % Duration of the retention phase
cueIntervalDuration = 0.8;           % Time interval between two cues
interStimulusInterval = 0.2;         % Interval between stimuli (Inter-Stimulus Interval)
firstCueDuration = 0.15;             % Duration of the first cue
secondCueDuration = 0.15;            % Duration of the second cue
interTrialInterval = 1;              % Time between trials

%% Experimental Setting Variables | Texts

BlockStarts_text = '\n\n\n Press the SPACE key to start the block.';

P2Outro_text = ['The end of the experiment!' ...
    '\n Thank you for your participation.'...
    '\n\n\n Press space to quit!'];

% Compose instruction text up to the bold part
P2Instruction_welcome = ['Welcome to the main phase of the experiment!\n\n'...
    'Please read the instructions carefully!'];

P2Instruction_text_part1 = sprintf(['You will see either three or six colors on the screen.\n' ...
    'They stay on the screen for %s seconds.\n\n' ...
    'Some of them will be the color sets you have just learned,\n' ...
    'and some of them will be new combinations.\n\n' ...
    'Focus on the fixation point and try to memorize the colors visually.\n' ...
    'Avoid verbalizing the colors-it may reduce your performance.\n\n' ...
    'Later, you will be asked to recall a color from a specific location.\n' ...
    'This location will be shown briefly with a cue (150 ms).\n'], num2str(encodingDuration));

% Bold part to highlight separately
P2Instruction_boldPart = 'If a second cue appears, report the color indicated by the second cue.\n\n';

% Final line
P2Instruction_text_end = 'Press the SPACE key to begin.';

pauseScreen = '\nYou paused the experiment, please try not to wait here much!\nIf you think there is a problem, please contact with the experimenter.\n\nIf not, the experiment will continue when you press the space';

P2Instruction_practice = ['Welcome to the practice session of the experiment!\n\n'...
    'Please read the instructions carefully!'];

P2Feedback_Correct = 'Nice!';
P2Feedback_Incorrect = 'Incorrect!';

%% Experimental Setting Variables | Hexagon, Cue, Probe Settings

hexRadius = screenXpixels /10;  % r, Radius of the hexagon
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
circleRadius = 20; % Radius in pixels
lineWidth = 2; % Width of the black outline in pixels
black = [0, 0, 0]; % RGB for black

% Define the bounding rectangle for the circle
circleRect = [xCenter - circleRadius, yCenter - circleRadius, ...
              xCenter + circleRadius, yCenter + circleRadius];

KbName('UnifyKeyNames'); % Standardize key naming across operating systems

ESC = KbName('ESCAPE'); % Define the escape key as 'ESC'
leftKey = KbName('a'); % Define the left action key as 'a'
rightKey = KbName('d'); % Define the right action key as 'd'
space = KbName('space'); % Define the spacebar key as 'space'
pauseKey = KbName('p'); % Define the pause action key as 'p'

if ~debug
    HideCursor(); %Hide the mouse cursor in the experiment, if debug 1
    ListenChar(0)
    %ListenChar(2); % Disable keyboard input in MATLAB command window
    % Use ListenChar(0) at the end of the experiment to re-enable input.
end

keyboardIndex = -1; % default -1 (all keyboards); For external keyboards, check GetKeyboardIndices then assign a value from that array
keyboardIndices = GetKeyboardIndices;

%% Experimental Setting Variables | Conditions

% Ten design cells, crossing the encoding display (chunk+nonchunk / chunk only /
% nonchunk only) with the cue structure (one-cue / two-cue within / two-cue
% across). See DesignMatrixMainr0013.m for the full column spec.

TrialNum = 50;   % must be a multiple of 10 so every cell is equally frequent
Blocks = 8;

DesignMatrix_main = DesignMatrixMainr0013(Blocks, TrialNum, SbjNo);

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

% 12x1 cell of the whole pool, used by the color wheel response mode and for
% looking up which pool color a response corresponds to.
ColorCells = num2cell(ColorPool, 2);

% Number of dots and their properties
dotNumber = 3;
dotSizePix = hexRadius*2/5;   % Size of each dot in pixels
colorWheelRadius = hexRadius / 2;
