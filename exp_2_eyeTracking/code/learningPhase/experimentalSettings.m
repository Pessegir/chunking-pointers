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
% Radius in pixels, derived from fixationDiameterDeg when a screen
% calibration exists so the cue is the same angular size on any monitor.
if useDegreeSizing && ~isempty(screenCal)
    circleRadius = fixationDiameterDeg * screenCal.pxPerDeg / 2;
else
    circleRadius = 20;   % legacy fallback, screen-fraction sizing
end
lineWidth = 2; % Width of the black outline in pixels
black = [0, 0, 0]; % RGB for black

startAngle = 330; % Starting angle of the arc in degrees
endAngle = 30; % Ending angle of the arc in degrees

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
        error('experimentalSettings:fixationMode', ...
              ['fixationMode must be ''always'', ''baselineAndCue'', ''baselineOnly'' ' ...
               'or ''never'', got ''%s''.'], fixationMode);
end

if ~fixCue
    fprintf(['NOTE: fixationMode = ''%s'' leaves the cue wedge without its circle\n' ...
             '      outline, which makes it hard to see which vertex is cued.\n' ...
             '      Use ''baselineAndCue'' unless that is deliberate.\n'], fixationMode);
end

KbName('UnifyKeyNames');

ESC = KbName('ESCAPE');
leftKey = KbName('a');
rightKey = KbName('d');
space = KbName('space');
pauseKey = KbName('p');

if ~debug
    HideCursor; %Hide the mouse cursor in the experiment, if debug 1
    % Keyboard echo is suppressed by the ListenChar(2) at the end of this file.
    % r0013LearningPhase.m calls ListenChar(0) when the phase finishes.
end

%%
% Number of dots and their properties
dotNumber = 3; % Define the number of dots
if useDegreeSizing
    dotSizePix = stimulusDiameterDeg * screenCal.pxPerDeg;
else
    dotSizePix = hexRadius*2/5;  % Compute dot size in pixels
end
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

% Colour pool. 'original' is the saturated set inherited from r0012;
% 'isoluminant' is a CIE L*a*b* set at constant lightness matched to the grey
% background, which removes the display-luminance confound from pupillometry
% at the cost of lower colour discriminability. See docs/ANALYSIS_PLAN.md.
switch colorPalette
    case 'original'
        paletteFile = 'ChunkColorSet_new.mat';
    case 'isoluminant'
        paletteFile = 'ChunkColorSet_isoluminant.mat';
    otherwise
        error('experimentalSettings:palette', ...
              'colorPalette must be ''original'' or ''isoluminant'', got ''%s''.', colorPalette);
end
paletteData = load(fullfile(projectRoot, 'stimuli', paletteFile)); % Load the 12-color pool
ChunkColorSet = paletteData.ChunkColorSet;

% The isoluminant pool carries its hue angles and L*/C*, which the continuous
% response wheel needs. The original pool has no hue circle, so these stay empty
% and the continuous wheel is refused for it.
if isfield(paletteData, 'paletteHues')
    paletteHues = paletteData.paletteHues;
    paletteLstar = paletteData.paletteLstar;
    paletteCstar = paletteData.paletteCstar;
else
    paletteHues = []; paletteLstar = []; paletteCstar = [];
end

nPool = numel(ChunkColorSet); % 4 pool cells of 3 colors = 12 colors
ColorCells = cell(nPool * 3, 1); % Initialize a cell array to hold individual colors

% Fill ColorCells with ordered colors from the pool. This stays at all 12
% colors: the response wheel and the color-index lookups index into it.
for i = 0:nPool*3-1
    ColorCells{i+1} = ChunkColorSet{mod(i,nPool)+1}(floor(i /nPool)+1, :);  % Extract and store each color
end

ColorMatrix = cell2mat(ColorCells); % Convert cell array to a numeric matrix (12x3)

% Hue angles, indexed by POOL index - i.e. the same index TargetPoolIdx uses.
%
% The palette file stores its hues in its own linear order (0, 30, 60 ... 330),
% but the loop above reads the pool cells INTERLEAVED, so ColorMatrix(i,:) is not
% the colour at paletteData.paletteHues(i) - it can be up to 180 deg away. That
% mismatch scored every continuous-wheel trial against the wrong reference in
% pilot sbj_88 (81.5% recorded as 16.6%, which reads as chance rather than as a
% bug). Deriving the hue from the colour that will actually be drawn removes the
% index from the problem entirely. See code/shared/srgbToLabHue.m.
if ~isempty(paletteHues)
    huesFromFile = paletteHues(:);
    paletteHues = srgbToLabHue(ColorMatrix);

    % If the file's own ordering ever matches the pool again this is silent;
    % while it does not, say so once, so the discrepancy is on the record.
    drift = abs(mod(huesFromFile - paletteHues + 180, 360) - 180);
    if max(drift) > 1
        fprintf(['NOTE: palette file hue order does not match the pool order ' ...
                 '(max %.0f deg).\n      Using hues measured from the pool ' ...
                 'colours, which is the correct reference.\n'], max(drift));
    end

    % The wheel is drawn at the palette's own L* and C*, so a colour reconstructed
    % from (L*, C*, hue) must come back to the pool colour. If it does not, the
    % pool and the wheel are in different colour spaces and angular error is
    % meaningless - refuse rather than collect unscoreable data.
    for i = 1:size(ColorMatrix, 1)
        if norm(labHueToSrgb(paletteLstar, paletteCstar, paletteHues(i)) ...
                - ColorMatrix(i,:)) > 0.02
            error('experimentalSettings:paletteHue', ...
                  ['Pool colour %d cannot be reconstructed from ' ...
                   'L*=%g C*=%g hue=%.1f. The palette is not a constant-L*, ' ...
                   'constant-C* hue circle, so the continuous wheel cannot ' ...
                   'score angular error against it.'], ...
                  i, paletteLstar, paletteCstar, paletteHues(i));
        end
    end
end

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
ColorAssignment.paletteName = colorPalette;      % which pool this participant saw
ColorAssignment.paletteFile = paletteFile;
ColorAssignment.paletteHues = paletteHues;    % [] for the original pool
ColorAssignment.paletteLstar = paletteLstar;
ColorAssignment.paletteCstar = paletteCstar;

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
p.colorPalette = colorPalette;
p.showHexagon = showHexagon;
p.screenCal = screenCal;
p.viewingDistanceCm = viewingDistanceCm;   % rig constant, eye to monitor
p.cameraDistanceCm = cameraDistanceCm;     % eye to camera; NaN until
                                           % eyeTrackRigGeometry has run
p.fixationMode = fixationMode;

% Learning schedule. Recorded because it changed on 2026-08-21 and the two
% versions are not comparable: sessions before it ran 12 study trials with a
% fixed-checkpoint 100%-in-a-window criterion, sessions after run 24 study
% trials with a consecutive-correct streak and restudy on error. Analysis that
% pools learning-phase data across participants has to know which it is looking
% at, and "how many trials did it take" only means something against the rule
% that stopped it.
p.nStudyTrials = nStudyTrials;
p.nTestMax = nTestMax;
p.learnStreakRequired = learnStreakRequired;
p.restudyDuration = restudyDuration;
p.feedbackDuration = feedbackDuration;


ListenChar(2);
