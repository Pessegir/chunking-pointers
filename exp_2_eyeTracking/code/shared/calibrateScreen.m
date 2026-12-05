function cal = calibrateScreen(window, screenXpixels, screenYpixels, grey, black, white, calibrationDir, forceRedo, expectedDistanceCm, toleranceCm)
%CALIBRATESCREEN  Measure pixels-per-degree using a credit card and a distance.
%
%   cal = calibrateScreen(window, screenXpixels, screenYpixels, grey, black, ...
%                         white, calibrationDir, forceRedo)
%
%   Returns a struct with:
%       .pxPerMm        pixels per millimetre on this display
%       .distanceCm     viewing distance entered by the experimenter
%       .pxPerDeg       pixels per degree of visual angle
%       .screenWmm      physical screen width in mm
%       .resolution     [width height] the calibration was made at
%       .host, .date
%
%   Why this exists: sizing stimuli as a fraction of screen width (the old
%   hexRadius = screenXpixels/10) means visual angle depends entirely on which
%   monitor is used and how far away the participant sits. Two labs running the
%   same code would present different-sized stimuli. Calibrating once per
%   machine and sizing in degrees fixes that.
%
%   The card is an ISO/IEC 7810 ID-1 card - any credit/debit/ID card, 85.60 mm
%   wide. The experimenter holds a real one against the screen and resizes the
%   on-screen rectangle until they match.
%
%   The result is cached per host and resolution, so this is a one-off per
%   machine unless forceRedo is true or the resolution changes.

CARD_WIDTH_MM = 85.60;   % ISO/IEC 7810 ID-1

if nargin < 8 || isempty(forceRedo), forceRedo = false; end
if nargin < 9, expectedDistanceCm = []; end
if nargin < 10 || isempty(toleranceCm), toleranceCm = 2; end

if ~isfolder(calibrationDir)
    mkdir(calibrationDir);
end

host = char(java.net.InetAddress.getLocalHost.getHostName);
host = regexprep(host, '[^\w-]', '_');
calFile = fullfile(calibrationDir, ...
    sprintf('screenCal_%s_%dx%d.mat', host, screenXpixels, screenYpixels));

%% Reuse a stored calibration unless told otherwise
if isfile(calFile) && ~forceRedo
    stored = load(calFile);
    cal = stored.cal;
    fprintf('Using stored screen calibration: %s\n', calFile);
    fprintf('  %.3f px/mm, %.1f cm viewing distance, %.2f px/deg\n', ...
            cal.pxPerMm, cal.distanceCm, cal.pxPerDeg);

    % A stale cache is the dangerous failure: the file is reused silently, so a
    % distance left over from an earlier rig configuration would size every
    % stimulus wrongly for every subsequent participant with nothing on screen
    % to reveal it. Abort rather than warn - this fires before the participant
    % has done anything, and the fix is one option.
    if ~isempty(expectedDistanceCm) && ...
            abs(cal.distanceCm - expectedDistanceCm) > toleranceCm
        error('calibrateScreen:distanceMismatch', ...
            ['Stored screen calibration says %.1f cm but viewingDistanceCm is %.1f cm\n' ...
             '(tolerance %.1f cm).\n\n' ...
             'Either the rig moved and the cache is stale, or the option is wrong.\n' ...
             '  - rig moved  -> set recalibrateScreen = true for one run and re-measure\n' ...
             '  - option wrong -> correct viewingDistanceCm in the entry point\n\n' ...
             'File: %s'], ...
            cal.distanceCm, expectedDistanceCm, toleranceCm, calFile);
    end
    return
end

%% Interactive card matching
KbName('UnifyKeyNames');
leftKey  = KbName('LeftArrow');
rightKey = KbName('RightArrow');
upKey    = KbName('UpArrow');
downKey  = KbName('DownArrow');
escKey   = KbName('ESCAPE');

% KbName('Return') returns TWO codes on Linux - [37 105], the main Return and
% the keypad Enter. `if keyCode(doneKeys)` would then be `if [1 0]`, and MATLAB
% requires every element of an `if` condition to be true, so pressing Enter
% would never register. Every key test below goes through any() for that reason.
doneKeys = [KbName('Return'), KbName('space')];

cardW = screenXpixels * 0.25;          % starting guess
aspect = 53.98 / CARD_WIDTH_MM;        % ID-1 is 85.60 x 53.98 mm

ShowCursor;
ListenChar(0);

instructions = ['Screen calibration\n\n' ...
    'Hold a bank or ID card flat against the screen.\n\n' ...
    'Resize the rectangle until it exactly matches the card.\n\n' ...
    'LEFT / RIGHT arrows: coarse      UP / DOWN arrows: fine\n\n' ...
    'Press ENTER or SPACE when it matches.      ESC to abort.'];

while true
    Screen('FillRect', window, grey);
    DrawFormattedText(window, instructions, 'center', screenYpixels*0.12, black);

    cardH = cardW * aspect;
    rect = CenterRectOnPoint([0 0 cardW cardH], screenXpixels/2, screenYpixels*0.65);
    Screen('FillRect', window, white, rect);
    Screen('FrameRect', window, black, rect, 3);

    % Live readout, so it is obvious the keys are doing something
    readout = sprintf('width: %.0f px      %.2f px/mm', cardW, cardW / CARD_WIDTH_MM);
    DrawFormattedText(window, readout, 'center', screenYpixels*0.88, black);

    Screen('Flip', window);

    [~, ~, keyCode] = KbCheck(-1);
    if any(keyCode(doneKeys))
        break
    elseif any(keyCode(escKey))
        ListenChar(0);
        error('calibrateScreen:cancelled', 'Calibration aborted with ESC.');
    elseif any(keyCode(rightKey))
        cardW = cardW + 4;
    elseif any(keyCode(leftKey))
        cardW = max(20, cardW - 4);
    elseif any(keyCode(upKey))
        cardW = cardW + 1;
    elseif any(keyCode(downKey))
        cardW = max(20, cardW - 1);
    end
    WaitSecs(0.02);
end
KbReleaseWait;

pxPerMm = cardW / CARD_WIDTH_MM;

%% Viewing distance
% Typed onto the Psychtoolbox window with GetEchoNumber rather than an inputdlg.
% A dialog raised while the fullscreen stimulus window is open sits underneath it
% and is very hard to reach, which is the same problem EyelinkInit's dummy-mode
% box causes - hence eyeTrackConnect running before the window opens.
distanceCm = [];
while isempty(distanceCm) || ~isfinite(distanceCm) || distanceCm <= 0
    Screen('FillRect', window, grey);
    Screen('Flip', window);

    distanceCm = GetEchoNumber(window, ...
        'Viewing distance from screen to eyes, in cm (then press ENTER): ', ...
        screenXpixels*0.15, screenYpixels*0.45, black, grey);

    if isscalar(distanceCm) && isfinite(distanceCm) && distanceCm > 0
        break
    end

    Screen('FillRect', window, grey);
    DrawFormattedText(window, 'Please type a positive number.', 'center', 'center', black);
    Screen('Flip', window);
    WaitSecs(1.5);
    distanceCm = [];
end
distanceCm = distanceCm(1);

% The opposite asymmetry to the cache check above: here the experimenter has
% just physically measured the rig, so their number is the truth and the option
% is what may be stale. Say so and continue.
if ~isempty(expectedDistanceCm) && abs(distanceCm - expectedDistanceCm) > toleranceCm
    warning('calibrateScreen:distanceDiffersFromOption', ...
        ['You entered %.1f cm but viewingDistanceCm is %.1f cm.\n' ...
         '         Using the measured %.1f cm. If the rig really did move, update\n' ...
         '         viewingDistanceCm in the entry point to match, or the NEXT run\n' ...
         '         will abort on the stored value.'], ...
        distanceCm, expectedDistanceCm, distanceCm);
    Screen('FillRect', window, grey);
    DrawFormattedText(window, sprintf(['You entered %.1f cm.\n\n' ...
        'The experiment expects %.1f cm.\n\n' ...
        'Using %.1f cm. Tell whoever maintains the code.'], ...
        distanceCm, expectedDistanceCm, distanceCm), 'center', 'center', black);
    Screen('Flip', window);
    WaitSecs(4);
end

%% Pixels per degree
% One degree subtends 2 * D * tan(0.5 deg) at distance D.
mmPerDeg = distanceCm * 10 * 2 * tand(0.5);
pxPerDeg = mmPerDeg * pxPerMm;

cal = struct('pxPerMm', pxPerMm, ...
             'distanceCm', distanceCm, ...
             'pxPerDeg', pxPerDeg, ...
             'screenWmm', screenXpixels / pxPerMm, ...
             'resolution', [screenXpixels screenYpixels], ...
             'host', host, ...
             'date', datestr(now));

save(calFile, 'cal');

fprintf('Screen calibration saved: %s\n', calFile);
fprintf('  %.3f px/mm  (screen is %.1f cm wide)\n', cal.pxPerMm, cal.screenWmm/10);
fprintf('  %.1f cm viewing distance -> %.2f px/deg\n', cal.distanceCm, cal.pxPerDeg);

if ~debugFlag()
    HideCursor;
end
end

% -------------------------------------------------------------------------
function d = debugFlag()
try
    d = evalin('base', 'debug');
catch
    d = 0;
end
end
