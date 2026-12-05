function window = ScreenSettings(PsychDef, debugmode, screenPreference, practicePhase, bgLevel)
    % ScreenSettings: Configures Psychtoolbox screen settings for an experiment.
    % Outputs are assigned to base workspace for visibility in Global Environment.
    %
    % bgLevel (optional) sets the window background as an sRGB level in 0-1.
    % It must be passed at OpenWindow time, because frames that do not
    % explicitly FillRect are cleared to it. Defaults to white/2, which is what
    % r0012 used. Pass paletteBackground(colorPalette) to keep the background
    % matched to the stimulus palette's lightness.

    % Set up Psychtoolbox with default settings
    PsychDefaultSetup(PsychDef);

    % Randomize and store random seed
    rng shuffle;
    rand_seed = rand;
    if nargin < 4
        % If practicePhase was not provided (less than 4 inputs), set its default value
        practicePhase = 0;
    else
        practicePhase = 1;
    end

    %% Screen setup
    screens = Screen('Screens');
    screenNumber = max(screens);

    white = WhiteIndex(screenNumber);
    black = BlackIndex(screenNumber);
    if nargin < 5 || isempty(bgLevel)
        grey = white / 2;
    else
        grey = white * bgLevel;
    end
    CueGrey = [0.9686, 0.9216, 0.9216];
    green = [0 1 0];
    red = [1 0 0];
    debug = debugmode;
    Screen('Preference', 'SkipSyncTests', screenPreference);

    if debug == 1
        [window, windowRect] = PsychImaging('OpenWindow', screenNumber, grey, ...
            [100 100 800 600], [], [], [], [], [], kPsychGUIWindow);
    else
        [window, windowRect] = PsychImaging('OpenWindow', screenNumber, grey);
    end

    [screenXpixels, screenYpixels] = Screen('WindowSize', window);
    [xCenter, yCenter] = RectCenter(windowRect);
    Screen('BlendFunction', window, GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    ifi = Screen('GetFlipInterval', window);

    Screen('TextSize', window, 32);
    Screen('TextFont', window, 'Courier');
    Screen('TextStyle', window, 1);

    %% Push variables to base workspace
    assignin('base', 'rand_seed', rand_seed);
    assignin('base', 'practicePhase', practicePhase);
    assignin('base', 'debug', debug);
    assignin('base', 'white', white);
    assignin('base', 'black', black);
    assignin('base', 'grey', grey);
    assignin('base', 'CueGrey', CueGrey);
    assignin('base', 'green', green);
    assignin('base', 'red', red);
    assignin('base', 'xCenter', xCenter);
    assignin('base', 'yCenter', yCenter);
    assignin('base', 'screenXpixels', screenXpixels);
    assignin('base', 'screenYpixels', screenYpixels);
    assignin('base', 'ifi', ifi);
    assignin('base', 'window', window);
    assignin('base', 'windowRect', windowRect);
end
