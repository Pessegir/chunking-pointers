function eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
%EYETRACKDRIFTCORRECT  Drift check / correction at the screen centre.
%
%   eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
%
%   Call at the START of each block, immediately after eyeTrackCalibrate. A
%   no-op when eye tracking is disabled or failed to initialize, so call sites
%   never need their own `if` guard.
%
%   WHY THIS EXISTS. Until 2026-08-17 the experiment ran no drift correction of
%   any kind. Pilot sbj_88 came out with a systematic gaze offset of 1.56 deg -
%   104% of the 1.5 deg AOI radius the analysis plan specifies - plus a further
%   +0.054 deg/min of horizontal drift across a ~7 minute block (r = +0.55,
%   p = 3e-13). Without a drift check there is nothing in the session that would
%   have shown that to the operator, and nothing in the data to correct against
%   except the ITI baselines, which the offline pipeline now has to fall back on.
%
%   The target is drawn on eyeTrack.defaults, so it sits on the same background
%   as the task (see eyeTrackSetup) - correcting drift on a different luminance
%   than the task would reintroduce exactly the pupil-size artefact the
%   correction is meant to remove.
%
%   A failed or skipped drift correction is not fatal. The operator can escape
%   out to the setup screen and recalibrate, and if the routine errors the block
%   still runs - losing a drift check must never cost a participant.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

try
    % Applies the measured offset to subsequent samples rather than only
    % reporting it. The trailing 1 lets the operator press ESC to fall through to
    % the camera setup screen and recalibrate if the offset is too large to fix.
    EyelinkDoDriftCorrection(eyeTrack.defaults, round(xCenter), round(yCenter), 1, 1);

    Eyelink('SetOfflineMode');
    Eyelink('Command', 'clear_screen 0');
    fprintf('Drift correction done.\n');

catch ME
    % Most often the operator skipped it, or the toolbox build does not accept
    % the applied-correction form. Neither is worth ending a session over.
    fprintf('Drift correction skipped (%s). Continuing.\n', ME.message);
    try
        Eyelink('SetOfflineMode');
        Eyelink('Command', 'clear_screen 0');
    catch
    end
end
end
