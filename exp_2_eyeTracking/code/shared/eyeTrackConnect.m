function eyeTrack = eyeTrackConnect(eyeTrack)
%EYETRACKCONNECT  Open the EyeLink connection, BEFORE the stimulus window.
%
%   eyeTrack = eyeTrackConnect(eyeTrack)
%
%   Must be called before ScreenSettings opens the Psychtoolbox window.
%
%   Why it is separate from eyeTrackSetup: when no tracker is reachable,
%   EyelinkInit puts up EyelinkDummyModeDlg - a normal dialog box asking whether
%   to continue in dummy mode. Called after the fullscreen PTB window exists,
%   that dialog is buried underneath it and is very hard to reach. Everything
%   that needs a window handle stays in eyeTrackSetup; only the connection
%   attempt happens here.
%
%   Expects from the entry point's option block:
%       .enabled   false skips the connection entirely
%
%   Adds:
%       .connected  true if EyelinkInit succeeded (real or dummy)
%       .dummy      true if the tracker fell back to dummy mode
%       .version, .versionString
%
%   On failure the experiment continues in behavioural-only mode: .enabled is
%   set false and every other eyeTrack* helper becomes a no-op.

eyeTrack.connected = false;
eyeTrack.dummy = false;
eyeTrack.initialized = false;

if ~eyeTrack.enabled
    fprintf('Eye tracking disabled in parameters.\n');
    return
end

fprintf('Connecting to the eye tracker (before the stimulus window opens)...\n');

try
    [result, dummy] = EyelinkInit();
    if result ~= 1
        error('eyeTrackConnect:init', 'EyelinkInit returned failure code %d', result);
    end

    eyeTrack.connected = true;
    eyeTrack.dummy = logical(dummy);

    [eyeTrack.version, eyeTrack.versionString] = Eyelink('GetTrackerVersion');
    fprintf('Connected to %s (version %d)\n', eyeTrack.versionString, eyeTrack.version);

    if eyeTrack.dummy
        fprintf('\n*** EYE TRACKER IS IN DUMMY MODE - no gaze data will be recorded. ***\n');
        fprintf('Stop now unless this run is only a test.\n\n');
    end

catch ME
    fprintf('\n*** EYE TRACKER CONNECTION FAILED ***\n');
    fprintf('Error: %s\n', ME.message);

    if contains(ME.message, 'MEX-file') || contains(ME.message, 'module could not be found')
        fprintf('This looks like an EyeLink SDK installation issue.\n');
        fprintf('  1. Install the SR Research EyeLink Developers Kit\n');
        fprintf('  2. Make sure the EyeLink Toolbox is on the MATLAB path\n');
    else
        fprintf('This may be a hardware connection issue.\n');
        fprintf('Ensure the EyeLink tracker is connected and powered on.\n');
    end

    fprintf('Continuing experiment in BEHAVIOURAL-ONLY mode.\n');
    fprintf('*************************************\n\n');

    eyeTrack.enabled = false;
    eyeTrack.connected = false;
end
end
