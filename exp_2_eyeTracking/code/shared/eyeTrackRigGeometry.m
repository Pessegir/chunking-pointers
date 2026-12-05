function cameraDistanceCm = eyeTrackRigGeometry(eyeTrack, window, screenXpixels, ...
                                                screenYpixels, screenCal, bgLevel)
%EYETRACKRIGGEOMETRY  Record the rig distances and size the calibrated region.
%
%   cameraDistanceCm = eyeTrackRigGeometry(eyeTrack, window, screenXpixels, ...
%                                          screenYpixels, screenCal, bgLevel)
%
%   Does two things, both of which have to happen AFTER experimentalSettings*
%   (which is where screenCal is created) and BEFORE the first
%   eyeTrackCalibrate:
%
%   1. Sends calibration_area_proportion / validation_area_proportion, derived
%      from the viewing distance so the calibrated region is constant in
%      DEGREES rather than in pixels.
%   2. Asks the experimenter for the eye-to-camera distance and writes it into
%      the EDF, so the one number that is allowed to vary between participants
%      is actually recorded.
%
%   Returns the camera distance in cm (NaN if not collected) so the caller can
%   put it in the saved `p` struct as well.
%
%   WHY THE AREA PROPORTION IS DERIVED AND NOT A CONSTANT
%
%   calibration_area_proportion takes a fraction of the screen in PIXELS. It
%   used to be hardcoded `0.5 0.5` here, which is only correct at one viewing
%   distance on one monitor. Because `a` is fixed in pixels while both screen
%   size and viewing distance vary, the first four participants were each
%   calibrated over a different angular region: 28.8 x 16.4 deg for sbj_51/61
%   at 57 cm on Rig A, but 23.5 x 13.3 deg for sbj_62 at 64 cm on the smaller
%   Rig B screen - leaving only 0.67 deg between the outermost stimulus and the
%   edge of the calibrated region.
%
%   The calibrated region is what makes an oversized display defensible: the
%   fit is an interpolation inside it and an extrapolation outside it. So the
%   quantity to hold constant is the region in degrees, not the fraction in
%   pixels. Holding the angle fixed is exact, not approximate - the half-extent
%   is atan(a*W/2/D), so preserving it just needs a proportional to D.
%
%   At 57 cm on Rig A this returns 0.500, i.e. identical to the old hardcoded
%   behaviour, so nothing changes for a session run at the original distance.
%
%   See docs/READ_BEFORE_TAKING_PARTICIPANTS.md for the measurement procedure
%   and the per-rig tables.

cameraDistanceCm = NaN;

if ~eyeTrack.enabled || ~isfield(eyeTrack, 'initialized') || ~eyeTrack.initialized
    return
end

%% 1. Calibrated region, held constant in degrees
if isempty(screenCal) || ~isfield(eyeTrack, 'calAreaDeg') || isempty(eyeTrack.calAreaDeg)
    % No screen calibration means stimuli were sized as a screen fraction, so
    % there is no degree-based region to preserve. Fall back to the historical
    % constant rather than guessing.
    warning('eyeTrackRigGeometry:noScreenCal', ...
        ['No screenCal or calAreaDeg - falling back to calibration_area_proportion\n' ...
         '         0.5 0.5. The calibrated region is then NOT comparable across\n' ...
         '         distances or rigs.']);
    Eyelink('command', 'calibration_area_proportion 0.5 0.5');
    Eyelink('command', 'validation_area_proportion 0.5 0.5');
else
    target = eyeTrack.calAreaDeg(:)';            % [width height], degrees
    screenPx = [screenXpixels screenYpixels];

    % Flat screen, so the half-extent of the region in mm is an exact tangent.
    halfPx = screenCal.distanceCm * 10 * tand(target/2) * screenCal.pxPerMm;
    a = 2 * halfPx ./ screenPx;

    if any(a > 1)
        % The requested region does not fit on this display at this distance.
        % Clamping is the right behaviour - the alternative is asking the
        % tracker to place targets off-screen - but it means the region is
        % smaller than requested, so say so loudly.
        achieved = 2 * atand(min(a, 1) .* screenPx / 2 / screenCal.pxPerMm / 10 ...
                             / screenCal.distanceCm);
        warning('eyeTrackRigGeometry:clamped', ...
            ['Requested calibrated region %.1f x %.1f deg does not fit at %.0f cm.\n' ...
             '         Clamped to the full screen: %.1f x %.1f deg.'], ...
            target(1), target(2), screenCal.distanceCm, achieved(1), achieved(2));
        a = min(a, 1);
    end

    Eyelink('command', 'calibration_area_proportion %.3f %.3f', a(1), a(2));
    Eyelink('command', 'validation_area_proportion %.3f %.3f', a(1), a(2));

    actual = 2 * atand(a .* screenPx / 2 / screenCal.pxPerMm / 10 / screenCal.distanceCm);
    fprintf('Calibrated region: %.1f x %.1f deg  (area proportion %.3f %.3f at %.0f cm)\n', ...
            actual(1), actual(2), a(1), a(2), screenCal.distanceCm);

    % The stimuli have to sit inside the region with room to spare, or the
    % mapping is extrapolating exactly where the data is.
    if isfield(eyeTrack, 'stimReachDeg') && ~isempty(eyeTrack.stimReachDeg)
        margin = min(actual)/2 - eyeTrack.stimReachDeg;
        fprintf('  stimuli reach %.1f deg; margin to the edge %.2f deg\n', ...
                eyeTrack.stimReachDeg, margin);
        if margin < 1.0
            warning('eyeTrackRigGeometry:tightMargin', ...
                ['Only %.2f deg between the outermost stimulus and the edge of the\n' ...
                 '         calibrated region. Widen eyeTrack.calAreaDeg or move the\n' ...
                 '         participant closer. Under 0 deg the stimuli are OUTSIDE it.'], margin);
        end
    end

    eyeTrackMessage(eyeTrack, sprintf('CAL_AREA_PROPORTION %.3f %.3f', a(1), a(2)));
    eyeTrackMessage(eyeTrack, sprintf('CAL_AREA_DEG %.2f %.2f', actual(1), actual(2)));
    eyeTrackMessage(eyeTrack, sprintf('VIEWING_DISTANCE_CM %.1f', screenCal.distanceCm));
    eyeTrackMessage(eyeTrack, sprintf('PX_PER_DEG_SCREENCAL %.3f', screenCal.pxPerDeg));
end

%% 2. Eye-to-camera distance - the one distance allowed to vary
% Viewing distance is fixed by the chinrest and the monitor mount, so it is a
% rig constant. Eye-to-CAMERA is adjusted per participant to get a clean
% pupil/CR image, which is legitimate: it scales apparent pupil size (a
% per-participant optical gain that cancels from every within-subject
% contrast) but does not touch gaze geometry. It was never recorded anywhere
% for sbj_51/61/62, and it cannot be recovered after the session - hence this
% prompt.
if ~isfield(eyeTrack, 'promptCameraDistance') || ~eyeTrack.promptCameraDistance
    return
end

if isempty(window)
    return                      % no display: nothing to prompt on
end

% The experimenter is asked for the distance to the FRONT FACE of the unit,
% not to the camera, because that is the surface a tape measure can actually
% reach. The camera sits CAMERA_RECESS_CM behind it, per the Duo manual, and
% the conversion is done here rather than in the experimenter's head - mental
% arithmetic at the start of a session is exactly where a multi-experimenter
% study loses consistency.
CAMERA_RECESS_CM = 7;        % Duo manual: camera is ~7 cm behind the front face
FRONT_IDEAL_CM   = 45;       % which puts the camera at the ideal ~52 cm
FRONT_MIN_CM     = 35;       % camera at 42 cm, the near end of the valid range
FRONT_MAX_CM     = 55;       % camera at 62 cm, the far end

prompt = sprintf([ ...
    'Distance from the participant''s EYE to the FRONT FACE of the\n' ...
    'eye tracker, in cm, then press ENTER.\n\n' ...
    'Aim for %d cm. Valid range %d-%d cm.\n' ...
    'Measure to the front of the plastic case, NOT to the lens -\n' ...
    'the code adds the %d cm camera recess for you.\n\n' ...
    'Do NOT measure the distance to the monitor here. That one is\n' ...
    'fixed by the chin rest at %.0f cm and is not asked for.\n\n' ...
    'cm: '], FRONT_IDEAL_CM, FRONT_MIN_CM, FRONT_MAX_CM, CAMERA_RECESS_CM, ...
    screenCal.distanceCm);

frontCm = [];
while true
    Screen('FillRect', window, bgLevel);
    Screen('Flip', window);

    d = GetEchoNumber(window, prompt, screenXpixels*0.10, screenYpixels*0.25, ...
                      BlackIndex(window), bgLevel);

    if isscalar(d) && isfinite(d) && d > 0
        frontCm = d(1);
        break
    end

    Screen('FillRect', window, bgLevel);
    DrawFormattedText(window, 'Please type a positive number.', 'center', 'center', ...
                      BlackIndex(window));
    Screen('Flip', window);
    WaitSecs(1.5);
end

cameraDistanceCm = frontCm + CAMERA_RECESS_CM;

% Out of range is a warning, not an error. The participant is already seated,
% and a recorded out-of-range value is far more useful than an aborted session.
% It is also shown on screen, because a console warning behind a fullscreen
% window is a warning nobody reads.
if frontCm < FRONT_MIN_CM || frontCm > FRONT_MAX_CM
    warning('eyeTrackRigGeometry:cameraOutOfRange', ...
        ['Eye to front of unit %.1f cm -> camera %.1f cm, outside the Portable\n' ...
         '         Duo''s 42-62 cm range (ideal 52). Tracking quality will suffer.\n' ...
         '         Reposition the unit if you can; the value is recorded either way.'], ...
        frontCm, cameraDistanceCm);
    Screen('FillRect', window, bgLevel);
    DrawFormattedText(window, sprintf([ ...
        'WARNING\n\n%.0f cm to the front of the unit puts the camera at\n' ...
        '%.0f cm, outside the valid %d-%d cm range.\n\n' ...
        'Move the eye tracker to about %d cm from the eye if you can,\n' ...
        'then restart this phase.\n\n' ...
        'The value has been recorded either way.'], ...
        frontCm, cameraDistanceCm, 42, 62, FRONT_IDEAL_CM), ...
        'center', 'center', BlackIndex(window));
    Screen('Flip', window);
    WaitSecs(6);
end

fprintf(['Eye to front of unit: %.1f cm  ->  eye to camera %.1f cm\n' ...
         '  (eye to monitor %.0f cm, fixed)\n'], ...
        frontCm, cameraDistanceCm, screenCal.distanceCm);

% Both numbers go in: the measurement that was actually taken, and the derived
% optical distance. If CAMERA_RECESS_CM is ever revised, the raw measurement is
% still there to recompute from.
eyeTrackMessage(eyeTrack, sprintf('CAMERA_FRONT_DISTANCE_CM %.1f', frontCm));
eyeTrackMessage(eyeTrack, sprintf('CAMERA_DISTANCE_CM %.1f', cameraDistanceCm));
end
