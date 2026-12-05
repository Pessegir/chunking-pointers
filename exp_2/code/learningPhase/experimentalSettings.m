%% Experimental Setting Variables | Durations

P1PreEncodingDuration = 0.15; % Set the duration of pre-encoding
P1EncodingDuration = 1; % Set the duration of encoding
P1InterStimulusInterval_retention = 0.8; % Set the duration of ISI_retention
P1InterStimulusInterval = 0.8; % Set the duration of ISI
P1CueDuration = 0.15; % Set the duration of Cue
ITI = 1; % Set the duration of ITI

%% Experimental Setting Variables | Texts

P1Instruction_text = ['Welcome to the learning phase of the experiment!\n' ...
    '\n Now, you will see a set of colors displayed for ' ...
    num2str(P1EncodingDuration) ' second. \n\nFocus on visually memorizing the colors.' ...
    '\n Please do not try to verbalize colors because it will worsen your performance.\n' ...
    '\n Afterward, you will be asked to remember a specific color from a specific location. \nThe location will be highlighted with a cue for 500 milliseconds.' ...
    '\n Then you will see different options, and be expected to choose the correct color that asked' ...
    '\n Press use mouse to choose the correct color on the wheel' ...
    '\n\n Press the SPACE key to continue.'];

P1Outro_text = ['Congratulations, you have learned them well!'...
    '\n\nThis was the end of the learning phase.'...
    '\nNow it is time for the main phase.'...
    '\n\nYou can close this window by pressing space and call the experimenter.'];

Welcoming = '\nWhen you press the SPACE key, the learning phase will start';

pauseScreen = '\nYou paused the experiment, please try not to wait here much!\nIf you think there is a problem, please contact with the experimenter.\n\nIf not, the experiment will continue when you press the space';

%Feedback
P1Feedback_Correct = 'Correct!';
P1Feedback_Incorrect = 'Incorrect! The set was:';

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
circleRadius = 20; % Radius in pixels (previous one: 16)
lineWidth = 2; % Width of the black outline in pixels
black = [0, 0, 0]; % RGB for black

startAngle = 330; % Starting angle of the arc in degrees
endAngle = 30; % Ending angle of the arc in degrees

% Define the bounding rectangle for the circle
circleRect = [xCenter - circleRadius, yCenter - circleRadius, ...
              xCenter + circleRadius, yCenter + circleRadius];
KbName('UnifyKeyNames');

ESC = KbName('ESCAPE');
leftKey = KbName('a');
rightKey = KbName('d');
space = KbName('space');
pauseKey = KbName('p');

if ~debug
    HideCursor; %Hide the mouse cursor in the experiment, if debug 1
    ListenChar(0)
    %ListenChar(2); % Disable keyboard input in MATLAB command window
    % Use ListenChar(0) at the end of the experiment to re-enable input.
end

%%
% Number of dots and their properties
dotNumber = 3; % Define the number of dots
dotSizePix = hexRadius*2/5;  % Compute dot size in pixels  
colorWheelRadius = hexRadius / 2;



%% 

% The two chunks sit on non-overlapping vertices and together fill the hexagon.
baseChunkCornerSet = [1,2,4; 3,5,6];  % Base corner indices for chunk positions

% Rotate the whole configuration by a random number of vertices for this
% participant, so the chunks are not always on the same corners of the hexagon.
% The rotation is rigid and element-wise, so the shape of each chunk and the
% color-to-vertex mapping within it are preserved - only the vertices change.
%   offset 0 -> [1,2,4; 3,5,6]      offset 1 -> [2,3,5; 4,6,1]
%   offset 2 -> [3,4,6; 5,1,2]      offset 3 -> [4,5,1; 6,2,3]   etc.
numVertices = 6;
rotationOffset = randi(numVertices) - 1;  % 0..5
ChunkCornerSet = mod(baseChunkCornerSet - 1 + rotationOffset, numVertices) + 1;

% Each chunk's gaps are exactly the other chunk's corners, since the two chunks
% partition the hexagon. Derived, so it follows the rotation automatically.
GapsCornerSet = ChunkCornerSet([2 1], :);  % Define corner indices for gap positions

% The main phase must place the chunks on exactly the same vertices, so the
% geometry is handed over rather than re-declared there.
ChunkConfig.baseChunkCornerSet = baseChunkCornerSet;
ChunkConfig.rotationOffset = rotationOffset;
ChunkConfig.ChunkCornerSet = ChunkCornerSet;
ChunkConfig.GapsCornerSet = GapsCornerSet;

load(fullfile(projectRoot, 'stimuli', 'ChunkColorSet_new.mat')); % Load the 12-color pool

nPool = numel(ChunkColorSet); % 4 pool cells of 3 colors = 12 colors
ColorCells = cell(nPool * 3, 1); % Initialize a cell array to hold individual colors

% Fill ColorCells with ordered colors from the pool. This stays at all 12
% colors: the response wheel and the color-index lookups index into it.
for i = 0:nPool*3-1
    ColorCells{i+1} = ChunkColorSet{mod(i,nPool)+1}(floor(i /nPool)+1, :);  % Extract and store each color
end

ColorMatrix = cell2mat(ColorCells); % Convert cell array to a numeric matrix (12x3)
randomIndices = randperm(size(ColorMatrix, 1)); % Shuffle colors randomly

% Split the pool for this participant: 6 colors become the two learned chunks,
% the other 6 are reserved as the main phase's non-chunk material.
nChunks = 2;
nChunkColors = nChunks * 3;
chunkIdx = randomIndices(1:nChunkColors);
nonChunkIdx = randomIndices(nChunkColors+1:end);

% Reallocate rather than overwrite in place - the pool cell is 1x4 and we need 1x2,
% otherwise cells 3 and 4 would keep stale pool colors and numel() would still say 4.
ChunkColorSet = cell(1, nChunks);
for i = 1:nChunks
    ChunkColorSet{i} = ColorMatrix(chunkIdx((i-1)*3 + (1:3)), :); % 3 colors per chunk
end

NonChunkColors = ColorMatrix(nonChunkIdx, :); % 6x3, never learned - main phase non-chunk pool

% Everything the main phase needs to reconstruct this participant's color split
ColorAssignment.ChunkColorSet = ChunkColorSet;   % 1x2 cell of 3x3 - learned chunks
ColorAssignment.NonChunkColors = NonChunkColors; % 6x3 - non-chunk pool
ColorAssignment.chunkIdx = reshape(chunkIdx, 3, nChunks)'; % pool indices, row = chunk
ColorAssignment.nonChunkIdx = nonChunkIdx;       % pool indices
ColorAssignment.ColorPool = ColorMatrix;         % 12x3 canonical order

save(fullfile(projectRoot, 'ChunkColorSetSampleTemp.mat'), 'ChunkColorSet', 'ColorAssignment', 'ChunkConfig'); % Handoff to the main phase
save(fullfile(sbj_folder_path, 'ChunkColorSetSampleTemp.mat'), 'ChunkColorSet', 'ColorAssignment', 'ChunkConfig'); % Save to subject-specific folder

% Prepare color set with original indices for use in color wheel
ColorCells_shuffled = cell2mat(ColorCells); % Flatten color cell array into matrix
ColorCells_shuffled = [ColorCells_shuffled (1:12)']; % Append original indices to color rows


% Save configurations and parameters to a struct
p.window = window;
p.xCenter = xCenter;
p.yCenter = yCenter;
p.winRect = windowRect;
p.screenXpixels = screenXpixels;
p.screenYpixels = screenYpixels;
p.grey = grey;
p.black = black;
p.white = white;

p.ColorCells = ColorCells;
p.ColorAssignment = ColorAssignment;
p.ChunkConfig = ChunkConfig;


ListenChar(2);
