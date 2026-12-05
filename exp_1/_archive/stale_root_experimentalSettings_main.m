%% Experimental Setting Variables | Durations
preEncodingCueDuration = 0.3;       % Duration of the pre-encoding phase   
encodingDuration = 2;                % Duration of the encoding phase
retentionDuration = 0.8;             % Duration of the retention phase
cueIntervalDuration = 0.8;           % Time interval between two cues
interStimulusInterval = 0.2;         % Interval between stimuli (Inter-Stimulus Interval)
firstCueDuration = 0.15;             % Duration of the first (possibly invalid) cue
secondCueDuration = 0.15;            % Duration of the second (possibly valid) cue
interTrialInterval = 1;              % Time between trials

%% Experimental Setting Variables | Texts

BlockInterval_text = [...
    '\n\n\n\n It is the end of the block. Now, you can rest for a while.'...
    '\n\n\n Remaining blocks: 10'...
    ' \n\n\n Press the SPACE key to continue.'];

BlockStarts_text = '\n\n\n Press the SPACE key to start the block.';

BlockStarts_betweenWeighted = ['Same Chunk *De-weighted* Block\n\n' ...
    'In the next block, on trials where a second cue appears, ' ...
    '\nthe first and second cues will most often come from **different** chunks.\n\n' ...
    'For example, if the first cue is from Chunk A, the second is more likely to be from Chunk B.\n\n' ...
    'Press the SPACE key to start the block.'];

BlockStarts_withinWeighted = ['Same Chunk *Weighted* Block\n\n' ...
    'In the next block, on trials where a second cue appears, ' ...
    '\nthe first and second cues will most often come from the **same** chunk.\n\n' ...
    'For example, if the first cue is from Chunk A, the second is more likely to be from Chunk A as well.\n\n' ...
    'Press the SPACE key to start the block.'];



P2End_text = ['The end of the experiment!' ...
    '\n Thank you for your participation.'...
    '\n You will see a bunch of questions after this page, please write responses to each in a clear and concise way.'...
    '\n You can write either in Turkish or English'];

P2Outro_text = ['The end of the experiment!' ...
    '\n Thank you for your participation.'...
    '\n\n\n Press space to quit!'];

% Compose instruction text up to the bold part
P2Instruction_welcome = ['Welcome to the main phase of the experiment!\n\n'...
    'Please read the instructions carefully!'];

P2Instruction_text_part1 = sprintf(['You will see two different chunks on the screen at the same time.\n' ...
    'In total, there will be six colors displayed for %s seconds.\n\n' ...
    'Focus on the fixation point and try to memorize the colors visually.\n' ...
    'Avoid verbalizing the colors—it may reduce your performance.\n\n' ...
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
% then eqıally space vertex endpoints around the edge of a circle. The extra
% angle ensures that the last point matches the first, closing the polygon.
% Rotates the hexagon by 30°, ensuring its flat sides align with the vertical axis.

anglesRad = anglesDeg * (pi / 180); % Convert angles from degrees to radians

% These points will be used as indexes of the colors
yPosVector = sin(anglesRad) .* hexRadius + yCenter; % 1x7 double, Y coordinates of the points defining out polygon, centred on the centre of the screen
xPosVector = cos(anglesRad) .* hexRadius + xCenter; % 1x7 double, X coordinates of the points defining out polygon, centred on the centre of the screen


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

keyboardIndex = -1; % default -1 (all keyboards); For external keyboars, check GetKeyboardIndices then assign a values from that array 
keyboardIndices = GetKeyboardIndices;   % This is not working properly I think, instead I  use manuel assignment of keyboards.    

%% Experimental Setting Variables | Conditions

%Assignments of probability distributions to the conditions 
% 1: Invalid cue and valid cue are the same
% 2: Invalid cue and valid cue are from different groups (chunk vs. nonchunked)
% 3: Invalid cue and valid cue are from the same groups (chunk and chunk, or vice versa) 
% A: 60% 1; 30% 2; 10% 3
% B: 60% 1; 10% 2; 30% 3
% C: 60% 1; 15% 2; 15% 3

TrialNum = 50;
Blocks = 8;

if proportional == 1
    DesignMatrix_main = DesignMatrixMainr0012_proportionalBlocks(Blocks, TrialNum, SbjNo);
else
    Blocks = 4;
    DesignMatrix_main = DesignMatrixMainr001C(Blocks, TrialNum);
end
    
DesignMatrix_main(:, 15) = SbjNo;
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_DesignMatrixDefault_main']),'DesignMatrix_main')

%% Experimental Setting Variables | Chunk, Triplet Settings

ChunkCornerSet = [1,4,5; 1,4,5; 2,3,6; 2,3,6]; % Indexes defining chunk positions
GapsCornerSet = [2,3,6; 2,3,6; 1,4,5; 1,4,5]; % Indexes defining gap positions

load('ChunkColorSetSampleTemp.mat');
% The part below creates 1x12 cell containing RGB values of each colors.
% Colors are ordered based on mod(i,4) to access easily later. 
% E.g., The colors of the first (1) chunk are in the 1, 5, 9 cells 
% E.g., Third chunk -> 3, 7, 11 etc.
ColorCells = cell(length(ChunkColorSet) * 3, 1);

for i = 0:length(ChunkColorSet)*3-1
    ColorCells{i+1} = ChunkColorSet{mod(i,4)+1}(floor(i /4)+1, :);
end

% Number of dots and their properties
dotNumber = 3;
dotSizePix = hexRadius*2/5;  % Size of each dot in pixels  