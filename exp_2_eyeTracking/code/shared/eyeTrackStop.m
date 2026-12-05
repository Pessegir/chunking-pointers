function eyeTrackStop(eyeTrack)
%EYETRACKSTOP  End recording for one trial.
%
%   A no-op when eye tracking is disabled or failed to initialize.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

WaitSecs(0.05);            % capture a little post-response gaze
Eyelink('StopRecording');
end
