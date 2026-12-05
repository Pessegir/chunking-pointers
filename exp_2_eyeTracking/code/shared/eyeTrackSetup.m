function eyeTrack = eyeTrackSetup(eyeTrack, window, screenXpixels, screenYpixels, SbjNo_str, preambleText, bgLevel)
%EYETRACKSETUP  Configure the EyeLink and open an EDF file.
%
%   eyeTrack = eyeTrackSetup(eyeTrack, window, screenXpixels, screenYpixels, ...
%                            SbjNo_str, preambleText, bgLevel)
%
%   bgLevel  the background grey the stimulus window was opened with, from
%            paletteBackground(). REQUIRED: the calibration and drift-correction
%            screens must sit on the same luminance as the task (see below).
%
%   Call AFTER the Psychtoolbox window is open, and after eyeTrackConnect has
%   already established the connection. The connection is made separately and
%   earlier because EyelinkInit's dummy-mode dialog would otherwise appear
%   underneath the fullscreen stimulus window.
%
%   Expects eyeTrack to already carry the configuration set in the entry point,
%   plus .connected from eyeTrackConnect:
%       .enabled      true/false
%       .connected    set by eyeTrackConnect
%       .mode         1 = remote (RTABLER), 0 = chin rest (MTABLER)
%       .calibration  'HV5' or 'HV9'
%       .filePrefix   up to 2 chars, e.g. 'LP' or 'MN'
%
%   Adds:
%       .initialized  true only if the tracker is really connected
%       .defaults     the EyelinkInitDefaults struct (needed for calibration)
%       .edfFile      the EDF filename opened on the host PC
%
%   If anything fails the experiment continues in BEHAVIOURAL-ONLY mode:
%   .enabled and .initialized are set false and every other eyeTrack* helper
%   becomes a no-op. Losing the tracker must never cost a participant.

eyeTrack.initialized = false;

if ~eyeTrack.enabled
    return
end

if ~isfield(eyeTrack, 'connected') || ~eyeTrack.connected
    fprintf('Eye tracker not connected - call eyeTrackConnect before opening the window.\n');
    fprintf('Continuing in BEHAVIOURAL-ONLY mode.\n');
    eyeTrack.enabled = false;
    return
end

fprintf('Configuring the eye tracker...\n');

try
    % Calibration graphics must match the experiment display.
    %
    % This was `WhiteIndex(window) / 2`, i.e. 0.5, with the comment "same grey as
    % the task". That was true only for colorPalette = 'original'. The isoluminant
    % palette opens the window at 0.6184 (paletteBackground), which is 0.341 in
    % linear luminance against 0.214 for 0.5 - the calibration screen was 37%
    % darker than the task, about eleven times a session.
    %
    % Why it matters beyond tidiness: pupil size changes with luminance, and the
    % apparent pupil centre shifts relative to the corneal reflection as the pupil
    % dilates. Calibrating at one pupil size and recording at another therefore
    % puts a systematic offset into every gaze coordinate. Pilot sbj_88 shows it:
    % a 1.56 deg bias (systematic ratio 0.91, so bias not scatter) against a
    % planned AOI radius of 1.5 deg.
    if nargin < 7 || isempty(bgLevel)
        error('eyeTrackSetup:bgLevel', ...
              ['bgLevel is required. Pass the same value given to ' ...
               'ScreenSettings, from paletteBackground(), so the calibration ' ...
               'screen matches the task background.']);
    end
    defaults = EyelinkInitDefaults(window);
    defaults.backgroundcolour = bgLevel * WhiteIndex(window);
    defaults.calibrationtargetcolour = BlackIndex(window);
    defaults.msgfontcolour = BlackIndex(window);
    EyelinkUpdateDefaults(defaults);
    eyeTrack.defaults = defaults;
    eyeTrack.bgLevel = bgLevel;

    % Head-support configuration
    if eyeTrack.mode == 1
        Eyelink('command', 'elcl_select_configuration = RTABLER'); % Remote mode
    else
        Eyelink('command', 'elcl_select_configuration = MTABLER'); % Chin rest mode
    end

    Eyelink('command', ['calibration_type = ' eyeTrack.calibration]);

    % Sampling rate. Requested here rather than left to whatever the Host PC was
    % last set to, because every pupil measure depends on knowing the real rate.
    % An EyeLink 1000 will refuse 1000 Hz in configurations that cannot reach it
    % (binocular recording commonly caps at 500), so fall back rather than assume
    % the request succeeded. Whatever is actually achieved lands back in
    % eyeTrack.sampleRate, is printed, and is written into the EDF below.
    eyeTrack.sampleRateRequested = eyeTrack.sampleRate;
    if isempty(eyeTrack.sampleRateRequested)
        eyeTrack.sampleRateRequested = 1000;
    end
    eyeTrack.sampleRate = NaN;

    for rate = unique([eyeTrack.sampleRateRequested, 500], 'stable')
        if Eyelink('command', 'sample_rate = %d', rate) == 0
            eyeTrack.sampleRate = rate;
            break
        end
        fprintf('Tracker refused sample_rate = %d Hz.\n', rate);
    end

    % Confirm against the tracker instead of trusting the command status - a
    % command can be accepted and still not change the rate.
    try
        [readOk, reply] = Eyelink('ReadFromTracker', 'sample_rate');
        reported = str2double(reply);
        if readOk == 0 && ~isnan(reported)
            if ~isnan(eyeTrack.sampleRate) && reported ~= eyeTrack.sampleRate
                fprintf(['Note: tracker reports %g Hz, not the %g Hz it accepted. ' ...
                         'Recording the reported value.\n'], reported, eyeTrack.sampleRate);
            end
            eyeTrack.sampleRate = reported;
        end
    catch
        % ReadFromTracker is missing in some toolbox versions; the command
        % status above is then the only signal available.
    end

    if isnan(eyeTrack.sampleRate)
        fprintf(['WARNING: could not set or read the sampling rate. The Host PC\n' ...
                 '         setting stands, and it is NOT recorded with the data.\n']);
    else
        fprintf('Sampling at %g Hz.\n', eyeTrack.sampleRate);
    end

    % Tracker configuration - tells the EyeLink how to map gaze to screen
    % coordinates. Must be set before calibration. This is a command, not a
    % message: it configures the tracker and does not appear in the EDF. The
    % matching DISPLAY_COORDS *message* is written after Openfile, below.
    Eyelink('command', 'screen_pixel_coords = %ld %ld %ld %ld', 0, 0, screenXpixels-1, screenYpixels-1);

    % What lands in the EDF and on the link.
    %
    % CAREFUL: the AREA token in these two lines selects the pupil-size FIELD,
    % not its unit. It does not pin area units - sbj_63 and sbj_64 recorded
    % `PUPIL DIAMETER` with these exact lines in place.
    Eyelink('command', 'file_event_filter = LEFT,RIGHT,FIXATION,SACCADE,BLINK,MESSAGE,BUTTON,INPUT');
    Eyelink('command', 'file_sample_data = LEFT,RIGHT,GAZE,HREF,AREA,HTARGET,GAZERES,STATUS,INPUT');
    Eyelink('command', 'link_event_filter = LEFT,RIGHT,FIXATION,SACCADE,BLINK,MESSAGE,BUTTON,INPUT');
    Eyelink('command', 'link_sample_data = LEFT,RIGHT,GAZE,GAZERES,AREA,HTARGET,STATUS,INPUT');

    % Pupil units. YES = diameter, NO = area (Psychtoolbox's own
    % EyelinkTests/testcalls.m: 'pupil_size_diameter = NO'; % no for pupil area).
    %
    % This MUST be declared here rather than inherited. It is a Host setting that
    % persists on the machine, so without this line every session silently takes
    % whatever the last person to use the room left behind: sbj_51/61/62 recorded
    % AREA and sbj_63/64 DIAMETER with no change to this code, and nothing warned
    % anyone. Declaring it also means another lab member's experiment cannot
    % inherit ours, and ours cannot inherit theirs.
    %
    % DIAMETER is the choice: it is what the field reports, the arbitrary units
    % are linear in the physical quantity rather than quadratic, and it is
    % recorded about 3x finer (one integer step is ~0.023% of the signal against
    % ~0.148% for area). sbj_51/61/62 convert with sqrt() on the RAW samples,
    % before any baseline subtraction - exact up to one constant, which cancels
    % in every within-participant contrast. Valid because all sessions run
    % ELCL_PROC CENTROID; under ellipse fitting, area and one axis are not
    % related by a square root.
    Eyelink('command', 'pupil_size_diameter = YES');

    % calibration_area_proportion / validation_area_proportion are NOT set here
    % any more. They are a fraction of the screen in PIXELS, so the correct
    % value depends on the viewing distance and the monitor - and screenCal,
    % which carries both, does not exist until experimentalSettings* has run,
    % which is after this function. eyeTrackRigGeometry sends them instead,
    % called right after experimentalSettings* and before the first calibration.
    % It derives them so the calibrated region is constant in DEGREES; see the
    % long comment in that file for why that matters.

    % EDF filenames are limited to 8 characters before the extension
    stem = [eyeTrack.filePrefix SbjNo_str];
    if numel(stem) > 8
        stem = stem(1:8);
    end
    eyeTrack.edfFile = [stem '.edf'];
    fprintf('Creating EDF file: %s\n', eyeTrack.edfFile);

    Eyelink('Openfile', eyeTrack.edfFile);

    Eyelink('command', 'add_file_preamble_text', preambleText);
    Eyelink('message', '%s', sprintf('PARTICIPANT %s', SbjNo_str));
    Eyelink('message', '%s', sprintf('EXPERIMENT_START %s', datestr(now)));

    % Everything below is a MESSAGE, so it must stay AFTER Openfile - messages
    % sent before the EDF exists are discarded by the tracker.

    % Screen geometry. Data Viewer reads DISPLAY_COORDS to know the resolution
    % the data was collected at, and offline AOI scoring needs it to interpret
    % gaze coordinates. This used to sit next to the screen_pixel_coords command
    % above, i.e. before Openfile, so it never reached the file.
    Eyelink('message', '%s', sprintf('DISPLAY_COORDS %d %d %d %d', 0, 0, screenXpixels-1, screenYpixels-1));

    % Sampling rate, so the analysis never has to guess it.
    if ~isnan(eyeTrack.sampleRate)
        Eyelink('message', '%s', sprintf('SAMPLE_RATE %g', eyeTrack.sampleRate));
    end

    % Which head-support configuration we ASKED for. The tracker separately logs
    % what it actually ended up in (ELCLCFG), and the two can differ - the pilot
    % requested MTABLER and the EDF records BTABLER. Both are needed, because
    % remote and head-stabilised modes differ in spatial noise and in how pupil
    % size scales with head distance, so mixing them across participants would be
    % a confound in the measurement itself.
    modeName = 'MTABLER (chin rest, head stabilised)';
    if eyeTrack.mode == 1
        modeName = 'RTABLER (remote, head target sticker)';
    end
    Eyelink('message', '%s', sprintf('TRACKING_MODE %d %s', eyeTrack.mode, modeName));

    % Pupil units, as a message as well as a command. The converter already
    % writes a `PUPIL DIAMETER` line at every recording start, but that is easy
    % to miss and impossible to grep for intent: this records that the unit was
    % CHOSEN here rather than inherited from whatever the Host was left in.
    Eyelink('message', '%s', 'PUPIL_UNITS DIAMETER');

    % Task and calibration background, so an analysis can confirm from the EDF
    % alone that the two matched rather than taking it on trust.
    Eyelink('message', '%s', sprintf('BACKGROUND_LEVEL %.4f', bgLevel));
    Eyelink('message', '%s', sprintf('CALIB_BACKGROUND %.4f', ...
        defaults.backgroundcolour / WhiteIndex(window)));

    eyeTrack.initialized = true;
    fprintf('Eye tracking configuration successful!\n');

catch ME
    fprintf('\n*** EYE TRACKING CONFIGURATION FAILED ***\n');
    fprintf('Error: %s\n', ME.message);

    if contains(ME.message, 'MEX-file') || contains(ME.message, 'module could not be found')
        fprintf('This appears to be an EyeLink SDK installation issue.\n');
        fprintf('  1. Install the SR Research EyeLink Developers Kit\n');
        fprintf('  2. Make sure the EyeLink Toolbox is on the MATLAB path\n');
    else
        fprintf('This may be a hardware connection issue.\n');
        fprintf('Ensure the EyeLink tracker is connected and powered on.\n');
    end

    fprintf('Continuing experiment in BEHAVIOURAL-ONLY mode.\n');
    fprintf('*********************************************\n\n');

    eyeTrack.enabled = false;
    eyeTrack.initialized = false;
end
end
