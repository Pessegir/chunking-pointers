function eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, boxSizePix)
%EYETRACKDRAWHOST  Outline the item positions on the EyeLink Host display.
%
%   eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, boxSizePix)
%
%   Draws a box at each of the six hexagon vertices and a cross at the centre, on
%   the Host PC's own display, so the operator can watch live gaze against the
%   positions that matter rather than against a blank screen. That is the fastest
%   way to notice a calibration going bad mid-block - gaze that lands
%   consistently beside the boxes rather than on them.
%
%   Off by default. Set hostDrawAOIs = true in the entry point to enable.
%
%   Must be called while the tracker is IDLE, i.e. before eyeTrackStart, and once
%   per trial: the Host clears its display when recording stops, so anything
%   drawn for one trial is gone by the next.
%
%   These are COMMANDS, not messages. They configure the Host display and never
%   enter the EDF, so the analysis is unaffected and the message-rate limit in
%   eyeTrackMessage does not apply. They do still cost link time - seven commands
%   per trial - which is why this is opt-in rather than always on.
%
%   A no-op when eye tracking is disabled or failed to initialize.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end
if ~isfield(eyeTrack, 'hostDrawAOIs') || ~eyeTrack.hostDrawAOIs
    return
end

try
    half = round(boxSizePix / 2);
    Eyelink('command', 'clear_screen 0');

    % Host colours are palette indices 0-15, not RGB.
    for v = 1:numel(xPosVector)
        x = round(xPosVector(v)); y = round(yPosVector(v));
        Eyelink('command', sprintf('draw_box %d %d %d %d 3', ...
            x - half, y - half, x + half, y + half));
    end

    Eyelink('command', sprintf('draw_cross %d %d 15', round(xCenter), round(yCenter)));
catch
    % Drawing on the operator's display is a convenience. If the Host refuses a
    % command, that must not cost the trial.
end
end
