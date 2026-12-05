function eyeTrackStart(eyeTrack)
%EYETRACKSTART  Begin recording for one trial.
%
%   Recording is started and stopped per trial, so the EDF has clean trial
%   boundaries. Costs a short settle at each trial onset, which is why this is
%   called before the trial's first flip rather than inside it.
%
%   A no-op when eye tracking is disabled or failed to initialize.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

Eyelink('Command', 'set_idle_mode');
WaitSecs(0.05);            % let the tracker settle before recording
Eyelink('StartRecording');
WaitSecs(0.05);            % record a few samples before the first stimulus
end
