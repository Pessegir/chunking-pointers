function drawHexFrame(window, showHexagon, showFixation, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth)
%DRAWHEXFRAME  Draw the standing trial frame: hexagon outline + fixation circle.
%
%   Called in EVERY interval of the trial so the visual context is constant
%   from encoding to response. In the original code the hexagon was drawn in
%   some intervals and not others, which meant the retention window and the
%   post-cue window - the two periods the gaze analysis compares - had
%   different spatial landmarks, and every on/off transition added a contour
%   and luminance transient to the pupil trace.
%
%   showHexagon comes from the entry point:
%       true  - hexagon outline visible throughout the trial
%       false - no hexagon at any point
%
%   showFixation is set per interval from `fixationMode`:
%       'baselineOnly' - fixation during the ITI and pre-encoding fixation only,
%                        so it anchors gaze where the pupil baseline is measured
%                        but does not compete for fixations during retention
%       'always'       - every interval
%       'never'        - nowhere
%   Call sites pass `fixBaseline` or `fixTrial`, both derived in
%   experimentalSettings_main.m / experimentalSettings.m.

if showHexagon
    Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
end

if showFixation
    Screen('FrameOval', window, black, circleRect, lineWidth);
end
end
